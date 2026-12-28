<script lang="ts">
	import { page } from '$app/state';
	import { hasLevel, type AdminLevel } from '$lib/adminLevel';
	import FormModal from '$lib/components/FormModal.svelte';
	import NewKeyModal from '$lib/components/NewKeyModal.svelte';
	import { formatUnits } from '$lib/format';

	let { data } = $props();
	const can = (need: AdminLevel) => hasLevel(page.data.user?.admin_level, need);
	let adding = $state(false);
	let newKey = $state('');
	let revoke = $state<(typeof data.api.keys)[number] | null>(null);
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

		<div class="top sec">
			<h2>API keys</h2>
			<button class="btn" type="button" disabled={!can('manager') || !data.links.length} onclick={() => (adding = true)}>New key</button>
		</div>
		<p class="note">Banks use a key to call the <a href="/developers">JEX API</a>. Representatives can make their own under Your country; you can make one for any country here. Only a hash is stored.</p>
		{#if data.api.keys.length === 0}
			<p class="note"><b>No keys yet.</b></p>
		{:else}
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
										<button type="button" class="btn ghost sm" disabled={!can('manager')} onclick={() => (revoke = k)}>Revoke</button>
									{/if}
								</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		{/if}

		<h2 class="sec">Balance statements</h2>
		<p class="note">The latest balance each bank reported for JEX's account (by API or a connection test), against JEX's ledger.</p>
		{#if data.api.statements.length === 0}
			<p class="note"><b>No statements yet.</b></p>
		{:else}
			<div class="scroll tbl">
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
			</div>
		{/if}
	</div>
</section>

<FormModal bind:open={adding} title="New API key" action="?/issueKey" submit="Create key" busyLabel="Creating…" disabled={!can('manager')} onsuccess={(d) => { newKey = String(d.key ?? ''); return true; }}>
	<label>
		Country
		<select name="nation" required>
			{#each data.links as l}<option value={l.code}>{l.name}</option>{/each}
		</select>
	</label>
	<label>Name <input name="label" required minlength="2" maxlength="80" placeholder="Central bank server" /></label>
</FormModal>
<NewKeyModal bind:key={newKey} />

<FormModal open={!!revoke} onclose={() => (revoke = null)} title="Revoke this key?" action="?/revokeKey" submit="Revoke key" busyLabel="Revoking…" danger disabled={!can('manager')}>
	<p><b>{revoke?.label}</b> for {revoke?.nation_name}. Their bank stops working with JEX until it gets a new key.</p>
	<input type="hidden" name="id" value={revoke?.id} />
</FormModal>
