<script lang="ts">
	import { page } from '$app/state';
	import { hasLevel, type AdminLevel } from '$lib/adminLevel';
	import { enhance } from '$app/forms';
	import { formatUnits } from '$lib/format';

	let { data, form } = $props();
	const can = (need: AdminLevel) => hasLevel(page.data.user?.admin_level, need);
	let busy = $state('');
	const submit = (name: string) => () => {
		busy = name;
		return async ({ update }: { update: (o?: { reset?: boolean }) => Promise<void> }) => {
			await update({ reset: false });
			busy = '';
		};
	};
	const msg = (name: string) => (form && 'form' in form && form.form === name ? form : null);
	const when = (iso: string) =>
		new Date(iso).toLocaleString('en-GB', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit', timeZone: 'UTC' }) + ' UTC';
	const LINK = { none: 'Not connected', unverified: 'Not tested', verified: 'Connected', failed: 'Test failed', hosted: 'Hosted', not_set_up: 'Bank not set up' } as const;
</script>

<svelte:head><title>Connections · Exchange admin · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Connections</h1>
		<p class="lede">How each country's bank talks to JEX. Connected banks serve the JEX Bank Protocol (jex-bank/2); their representatives enter the address and key and run the test.</p>

		<div class="scroll tbl">
			<table>
				<thead><tr><th>Country</th><th>Status</th><th>Bank address</th><th>JEX's account</th><th class="n">Balance</th><th>Last test</th></tr></thead>
				<tbody>
					{#each data.links as l}
						<tr>
							<td><a href="/country/{l.code}"><b>{l.code}</b> {l.name}</a>{#if l.is_sandbox}{' '}<span class="pill warn">Test</span>{/if}</td>
							<td><span class="pill" class:good={l.link_status === 'verified' || l.link_status === 'hosted'} class:warn={l.link_status === 'failed'} class:plain={['none', 'unverified', 'not_set_up'].includes(l.link_status)}>{LINK[l.link_status]}</span>{#if l.bank_name}<br /><span class="note">{l.bank_name}</span>{/if}</td>
							<td class="note">{#if l.base_url}<code>{l.base_url}</code>{:else if l.membership === 'hosted'}On JEX{:else}–{/if}</td>
							<td><code>{l.jex_account_number ?? '–'}</code></td>
							<td class="n num">{l.balance != null && l.decimals != null ? `${formatUnits(l.balance, l.decimals, l.decimals)} ${l.currency}` : '–'}</td>
							<td class="note">{l.last_check_at ? when(l.last_check_at) : '–'}</td>
						</tr>
					{:else}
						<tr><td colspan="6" class="note">No countries yet.</td></tr>
					{/each}
				</tbody>
			</table>
		</div>

		<h2 class="sec">API keys</h2>
		<p class="note">Banks use a key to call the <a href="/developers">JEX API</a>. Representatives can make their own under Your country; you can make one for any country here. Only a hash is stored.</p>
		<div class="tools">
			<div class="card">
				<h3>New key</h3>
				<form class="form" method="POST" action="?/issueKey" use:enhance={submit('key')}>
					<div class="row">
						<label>
							Country
							<select name="nation" required>
								{#each data.links as l}<option value={l.code}>{l.name}</option>{/each}
							</select>
						</label>
						<label>Name <input name="label" required minlength="2" maxlength="80" placeholder="Central bank server" /></label>
					</div>
					{#if msg('key')?.error}<p class="error">{msg('key')?.error}</p>{/if}
					<div class="row"><button class="btn" disabled={!can('manager') || busy === 'key'}>Create key</button></div>
				</form>
				{#if form && 'key' in form && form.key}
					<div class="newkey" role="status">
						<p class="ok">{form.ok}</p>
						<code>{form.key}</code>
						<button class="btn ghost" type="button" onclick={() => navigator.clipboard.writeText(String(form.key))}>Copy</button>
					</div>
				{/if}
			</div>
			<div class="card">
				<h3>Balance statements</h3>
				<p class="note">The latest balance each bank reported for JEX's account (by API or a connection test), against JEX's ledger.</p>
				{#if data.api.statements.length === 0}
					<p class="note"><b>No statements yet.</b></p>
				{:else}
					<table>
						<thead><tr><th>Country</th><th class="n">Reported</th><th class="n">Ledger</th><th>When</th></tr></thead>
						<tbody>
							{#each data.api.statements as st}
								<tr>
									<td>{st.nation_name} {#if st.matches}<span class="pill good">Matches</span>{:else}<span class="pill warn">Differs</span>{/if}</td>
									<td class="n num">{formatUnits(st.reported_balance, st.decimals, st.decimals)} {st.currency}</td>
									<td class="n num">{formatUnits(st.expected_balance, st.decimals, st.decimals)}</td>
									<td class="note">{when(st.as_of)}</td>
								</tr>
							{/each}
						</tbody>
					</table>
				{/if}
			</div>
		</div>

		{#if data.api.keys.length}
			{#if msg('keys')?.error}<p class="error">{msg('keys')?.error}</p>{/if}
			{#if msg('keys')?.ok}<p class="ok">{msg('keys')?.ok}</p>{/if}
			<div class="scroll tbl">
				<table>
					<thead><tr><th>Country</th><th>Name</th><th>Key</th><th>Created</th><th>Last used</th><th></th></tr></thead>
					<tbody>
						{#each data.api.keys as k}
							<tr class:revoked={k.revoked_at}>
								<td>{k.nation_name}</td>
								<td>{k.label}</td>
								<td><code>{k.prefix}…</code></td>
								<td class="note">{when(k.created_at)}</td>
								<td class="note">{k.last_used_at ? when(k.last_used_at) : 'Never'}</td>
								<td class="n">
									{#if k.revoked_at}
										<span class="pill warn">Revoked</span>
									{:else}
										<form method="POST" action="?/revokeKey" use:enhance={submit('keys')} onsubmit={(e) => { if (!confirm(`Revoke ${k.label} for ${k.nation_name}? Their bank stops working with JEX until it gets a new key.`)) e.preventDefault(); }}>
											<input type="hidden" name="id" value={k.id} />
											<button class="btn ghost" disabled={!can('manager')}>Revoke</button>
										</form>
									{/if}
								</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		{/if}
	</div>
</section>
