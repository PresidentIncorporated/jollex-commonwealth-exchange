<script lang="ts">
	import { enhance } from '$app/forms';
	import { TIER_RULES, type Tier } from '@jex/core';
	import { cwu, formatUnits, tierLabel } from '$lib/format';

	let { data, form } = $props();
	const ex = $derived(data.exchange);
	const noJar = $derived(ex.nations.filter((n) => n.currency && !n.has_pool && n.tier !== 'suspended'));
	const hostedNoBank = $derived(ex.nations.filter((n) => n.membership === 'hosted' && n.currency && !n.has_bank));

	// Prefill the add-country form from an approved application.
	let pick = $state('');
	let nation = $state({ code: '', name: '', membership: 'connected', currency_code: '', currency_name: '', symbol: '', decimals: '2' });
	function prefill() {
		const a = ex.approved_applications.find((x) => x.id === pick);
		if (!a) return;
		nation = {
			...nation,
			name: a.country_name,
			membership: a.bank_mode === 'hosted' ? 'hosted' : 'connected',
			currency_code: a.currency_code,
			currency_name: a.currency_name
		};
	}

	// Opening a jar: show the price it will start at.
	let jarCur = $state('');
	let jarAmount = $state('');
	let jarStart = $state('50000');
	const jarDecimals = $derived(ex.nations.find((n) => n.currency?.code === jarCur)?.currency?.decimals ?? 2);
	const startPrice = $derived.by(() => {
		const a = Number(jarAmount.replace(/,/g, ''));
		const s = Number(jarStart.replace(/,/g, ''));
		return a > 0 && s > 0 ? s / a : 0;
	});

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
	const TIERS: Tier[] = ['probation', 'member', 'trusted', 'suspended'];
</script>

<svelte:head><title>Exchange admin · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<div class="head">
			<h1>Exchange admin</h1>
			<a class="btn ghost" href="/exchange">See rates and jars</a>
		</div>
		<p class="lede">Add countries, open and pause their jars, change levels, and give central banks API keys.</p>

		<div class="stats">
			<div><span class="note">Left in the Reserve</span><b>{cwu(ex.reserve_micro, 0)} CWU</b></div>
			<div><span class="note">Countries</span><b>{ex.nations.length}</b></div>
			<div><span class="note">Jars open</span><b>{ex.markets.filter((m) => m.status === 'active').length} of {ex.markets.length}</b></div>
		</div>

	</div>
</section>

<section class="band alt">
	<div class="wrap tools">
		<div class="card">
			<h2>Add a country</h2>
			<p class="note">Adds the country and its currency. It starts at the Member level.</p>
			{#if ex.approved_applications.length}
				<label>
					Fill in from an approved application
					<select bind:value={pick} onchange={prefill}>
						<option value="">Choose…</option>
						{#each ex.approved_applications as a}<option value={a.id}>{a.country_name} ({a.currency_code})</option>{/each}
					</select>
				</label>
			{/if}
			<form class="form" method="POST" action="?/addNation" use:enhance={submit('nation')}>
				<div class="row">
					<label>Country code <input name="code" bind:value={nation.code} required maxlength="2" pattern={'[A-Za-z]{2}'} placeholder="JL" /><span class="hint">2 letters</span></label>
					<label>Country name <input name="name" bind:value={nation.name} required maxlength="120" /></label>
				</div>
				<div class="row">
					<label>
						Banking
						<select name="membership" bind:value={nation.membership}>
							<option value="connected">Connected (own central bank)</option>
							<option value="hosted">Hosted on JEX</option>
						</select>
					</label>
					<label>
						Level
						<select name="tier">
							<option value="member">Member</option>
							<option value="probation">Probation</option>
							<option value="trusted">Trusted</option>
						</select>
					</label>
				</div>
				<div class="row">
					<label>Currency code <input name="currency_code" bind:value={nation.currency_code} required maxlength="4" pattern={'[A-Za-z]{3,4}'} /></label>
					<label>Currency name <input name="currency_name" bind:value={nation.currency_name} required maxlength="120" /></label>
				</div>
				<div class="row">
					<label>Symbol <input name="symbol" bind:value={nation.symbol} required maxlength="4" /></label>
					<label>Decimal places <input name="decimals" type="number" min="0" max="6" bind:value={nation.decimals} required /></label>
				</div>
				{#if msg('nation')?.error}<p class="error">{msg('nation')?.error}</p>{/if}
				{#if msg('nation')?.ok}<p class="ok">{msg('nation')?.ok}</p>{/if}
				<button class="btn" disabled={busy === 'nation'}>Add country</button>
			</form>
		</div>

		<div class="card">
			<h2>Open a jar</h2>
			<p class="note">The country's money comes from JEX's account at its central bank. The starting CWU comes from the Reserve and can never be paid out.</p>
			{#if msg('pool')?.ok}<p class="ok">{msg('pool')?.ok}</p>{/if}
			{#if noJar.length === 0}
				<p class="note"><b>Every country with a currency already has a jar.</b></p>
			{:else}
				<form class="form" method="POST" action="?/openPool" use:enhance={submit('pool')}>
					<label>
						Currency
						<select name="currency" bind:value={jarCur} required>
							<option value="">Choose…</option>
							{#each noJar as n}<option value={n.currency?.code}>{n.currency?.code} · {n.name}</option>{/each}
						</select>
					</label>
					<div class="row">
						<label>Amount of {jarCur || 'currency'} <input name="amount" inputmode="decimal" bind:value={jarAmount} required /><span class="hint">{jarDecimals} decimal places</span></label>
						<label>Starting CWU <input name="starting_cwu" inputmode="decimal" bind:value={jarStart} required /><span class="hint">At most 1,000,000</span></label>
					</div>
					<label>Fee (basis points) <input name="fee_bps" type="number" min="0" max="1000" value="30" /><span class="hint">30 = 0.3%</span></label>
					{#if startPrice}
						<p class="note">Starting price: 1 {jarCur || 'unit'} = {startPrice.toLocaleString('en-GB', { maximumSignificantDigits: 6 })} CWU</p>
					{/if}
					{#if msg('pool')?.error}<p class="error">{msg('pool')?.error}</p>{/if}
					<button class="btn" disabled={busy === 'pool'}>Open jar</button>
				</form>
			{/if}
		</div>

		<div class="card">
			<h2>Pause or reopen a jar</h2>
			{#if ex.markets.length === 0}
				<p class="note">No jars yet.</p>
			{:else}
				<form class="form" method="POST" action="?/poolStatus" use:enhance={submit('status')}>
					<div class="row">
						<label>
							Jar
							<select name="currency" required>
								{#each ex.markets as m}<option value={m.code}>{m.code} ({m.status === 'active' ? 'open' : 'paused'})</option>{/each}
							</select>
						</label>
						<label>
							Set to
							<select name="status">
								<option value="paused">Paused</option>
								<option value="active">Open</option>
							</select>
						</label>
					</div>
					<label>Reason <input name="reason" maxlength="500" /><span class="hint">Needed when pausing</span></label>
					{#if msg('status')?.error}<p class="error">{msg('status')?.error}</p>{/if}
					{#if msg('status')?.ok}<p class="ok">{msg('status')?.ok}</p>{/if}
					<button class="btn ghost" disabled={busy === 'status'}>Save</button>
				</form>
			{/if}
		</div>

		<div class="card">
			<h2>Change a country's level</h2>
			<p class="note">The level sets the trading limit: {TIERS.filter((t) => t !== 'suspended').map((t) => `${tierLabel(t)} ${cwu(TIER_RULES[t].tradingLimit, 0)}`).join(', ')} CWU.</p>
			{#if ex.nations.length === 0}
				<p class="note">No countries yet.</p>
			{:else}
				<form class="form" method="POST" action="?/setTier" use:enhance={submit('tier')}>
					<div class="row">
						<label>
							Country
							<select name="nation" required>
								{#each ex.nations as n}<option value={n.code}>{n.name} ({tierLabel(n.tier)})</option>{/each}
							</select>
						</label>
						<label>
							New level
							<select name="tier">
								{#each TIERS as t}<option value={t}>{tierLabel(t)}</option>{/each}
							</select>
						</label>
					</div>
					<label>Reason <input name="reason" maxlength="500" /><span class="hint">Needed when suspending</span></label>
					{#if msg('tier')?.error}<p class="error">{msg('tier')?.error}</p>{/if}
					{#if msg('tier')?.ok}<p class="ok">{msg('tier')?.ok}</p>{/if}
					<button class="btn ghost" disabled={busy === 'tier'}>Save</button>
				</form>
			{/if}
		</div>

		{#if hostedNoBank.length}
			<div class="card">
				<h2>Set up a hosted bank</h2>
				<p class="note">Creates the bank's main accounts and makes someone its governor. They need a JEX login first.</p>
				<form class="form" method="POST" action="?/setupBank" use:enhance={submit('bank')}>
					<div class="row">
						<label>
							Country
							<select name="nation" required>
								{#each hostedNoBank as n}<option value={n.code}>{n.name}</option>{/each}
							</select>
						</label>
						<label>Governor's email <input name="governor" type="email" required /></label>
					</div>
					{#if msg('bank')?.error}<p class="error">{msg('bank')?.error}</p>{/if}
					{#if msg('bank')?.ok}<p class="ok">{msg('bank')?.ok}</p>{/if}
					<button class="btn" disabled={busy === 'bank'}>Set up bank</button>
				</form>
			</div>
		{/if}
	</div>
</section>

<section class="band">
	<div class="wrap">
		<h2>Countries</h2>
		{#if ex.nations.length === 0}
			<div class="empty"><b>No countries yet</b>Approved applications can be added above.</div>
		{:else}
			<div class="scroll">
				<table>
					<thead><tr><th>Country</th><th>Banking</th><th>Level</th><th>Currency</th><th>Jar</th><th>Governors</th></tr></thead>
					<tbody>
						{#each ex.nations as n}
							<tr>
								<td><b>{n.code}</b> {n.name}{#if n.is_sandbox} <span class="pill warn">Test</span>{/if}</td>
								<td>{n.membership === 'hosted' ? 'Hosted' : 'Connected'}{#if n.membership === 'hosted'}<br /><span class="note">{#if n.has_bank}<a href="/bank/{n.code.toLowerCase()}">Bank</a>{:else}No bank yet{/if}</span>{/if}</td>
								<td><span class="pill" class:warn={n.tier === 'suspended' || n.tier === 'probation'}>{tierLabel(n.tier)}</span>{#if n.suspension_reason}<br /><span class="note">{n.suspension_reason}</span>{/if}</td>
								<td>{#if n.currency}{n.currency.symbol} {n.currency.code}{:else}<span class="note">None</span>{/if}</td>
								<td>{n.has_pool ? 'Yes' : 'No'}</td>
								<td class="note">{n.governors.join(', ') || '–'}</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		{/if}
	</div>
</section>

<section class="band alt">
	<div class="wrap">
		<h2>API keys</h2>
		<p class="note">Connected central banks use a key to call the <a href="/developers">JEX API</a>. Only a hash is stored, so a key is shown once. Keys must stay on the bank's server.</p>
		<div class="tools">
			<div class="card">
				<h3>New key</h3>
				{#if ex.nations.length === 0}
					<p class="note">Add a country first.</p>
				{:else}
					<form class="form" method="POST" action="?/issueKey" use:enhance={submit('key')}>
						<div class="row">
							<label>
								Country
								<select name="nation" required>
									{#each ex.nations as n}<option value={n.code}>{n.name}</option>{/each}
								</select>
							</label>
							<label>Name <input name="label" required minlength="2" maxlength="80" placeholder="Central bank server" /></label>
						</div>
						{#if msg('key')?.error}<p class="error">{msg('key')?.error}</p>{/if}
						<button class="btn" disabled={busy === 'key'}>Create key</button>
					</form>
				{/if}
				{#if form && 'key' in form && form.key}
					<div class="newkey" role="status">
						<p class="ok">{form.ok}</p>
						<code>{form.key}</code>
						<button class="btn ghost sm" type="button" onclick={() => navigator.clipboard.writeText(String(form.key))}>Copy</button>
					</div>
				{/if}
			</div>
			<div class="card">
				<h3>Balance statements</h3>
				<p class="note">The latest balance each central bank reported for JEX's account there, against JEX's ledger.</p>
				{#if data.api.statements.length === 0}
					<p class="note"><b>No statements yet.</b></p>
				{:else}
					<table>
						<thead><tr><th>Country</th><th class="n">Reported</th><th class="n">Ledger</th><th>When</th></tr></thead>
						<tbody>
							{#each data.api.statements as st}
								<tr>
									<td>{st.nation_name} {#if st.matches}<span class="pill good">Matches</span>{:else}<span class="pill warn">Differs</span>{/if}</td>
									<td class="n">{formatUnits(st.reported_balance, st.decimals, st.decimals)} {st.currency}</td>
									<td class="n">{formatUnits(st.expected_balance, st.decimals, st.decimals)}</td>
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
			<div class="scroll" style="margin-top:16px">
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
								<td>
									{#if k.revoked_at}
										<span class="pill warn">Revoked</span>
									{:else}
										<form method="POST" action="?/revokeKey" use:enhance={submit('keys')} onsubmit={(e) => { if (!confirm(`Revoke ${k.label} for ${k.nation_name}? Their bank stops working with JEX until it gets a new key.`)) e.preventDefault(); }}>
											<input type="hidden" name="id" value={k.id} />
											<button class="btn ghost sm">Revoke</button>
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

<style>
	.newkey {
		margin-top: 14px;
		display: grid;
		gap: 8px;
		justify-items: start;
	}
	.newkey code {
		word-break: break-all;
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 8px;
		padding: 8px 10px;
		font-size: 13px;
	}
	.revoked {
		opacity: 0.6;
	}
	.sm {
		min-height: 34px;
		padding: 0 12px;
		font-size: 14px;
	}
	td form {
		margin: 0;
	}
	.head {
		display: flex;
		align-items: center;
		justify-content: space-between;
		gap: 12px;
		flex-wrap: wrap;
	}
	.stats {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(180px, 1fr));
		gap: 12px;
		margin: 20px 0 8px;
	}
	.stats div {
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
		padding: 14px 16px;
		display: grid;
		gap: 4px;
	}
	.stats b {
		font-size: 20px;
	}
	.tools {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(min(100%, 420px), 1fr));
		gap: 16px;
	}
	.card {
		background: var(--bg);
		border: 1px solid var(--line);
		border-radius: 14px;
		padding: 18px 20px;
	}
	.card h2 {
		margin-top: 0;
	}
	h2 {
		margin-top: 28px;
	}
	select {
		width: 100%;
	}
</style>
