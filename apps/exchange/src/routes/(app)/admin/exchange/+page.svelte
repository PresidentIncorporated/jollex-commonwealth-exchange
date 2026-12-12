<script lang="ts">
	import { enhance } from '$app/forms';
	import { TIER_RULES, type Tier } from '@jex/core';
	import { cwu, formatUnits, priceInCwu, tierLabel } from '$lib/format';
	import CrossRates from '$lib/components/CrossRates.svelte';

	let { data, form } = $props();
	const ex = $derived(data.exchange);
	const live = $derived(ex.markets.filter((m) => !m.is_sandbox));
	const shown = $derived(live.length ? live : ex.markets);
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
	const TIERS: Tier[] = ['probation', 'member', 'trusted', 'suspended'];
</script>

<svelte:head><title>Exchange · JEX admin</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Exchange</h1>
		<p class="lede">Current rates, every jar, and the tools to add countries and open their jars.</p>

		<div class="stats">
			<div><span class="note">Left in the Reserve</span><b>{cwu(ex.reserve_micro, 0)} CWU</b></div>
			<div><span class="note">Countries</span><b>{ex.nations.length}</b></div>
			<div><span class="note">Jars open</span><b>{ex.markets.filter((m) => m.status === 'active').length} of {ex.markets.length}</b></div>
		</div>

		<h2>Jars</h2>
		{#if ex.markets.length === 0}
			<div class="empty"><b>No jars yet</b>Add a country and its currency below, then open its jar.</div>
		{:else}
			<div class="scroll">
				<table>
					<thead>
						<tr>
							<th>Currency</th><th>Country</th><th>Level</th><th class="n">Price (CWU)</th><th class="n">Jar</th><th class="n">Paid-in / limit</th><th>Status</th>
						</tr>
					</thead>
					<tbody>
						{#each ex.markets as m}
							<tr>
								<td><b>{m.code}</b> <span class="note">{m.name}</span>{#if m.is_sandbox}<br /><span class="pill warn">Test</span>{/if}</td>
								<td>{m.nation_name}</td>
								<td><span class="pill" class:warn={m.tier === 'suspended' || m.tier === 'probation'}>{tierLabel(m.tier)}</span></td>
								<td class="n">{priceInCwu(m.cwu_reserve, m.currency_reserve, m.decimals)}</td>
								<td class="n">{formatUnits(m.currency_reserve, m.decimals, 0)} {m.code}<br /><span class="note">{cwu(m.cwu_reserve, 0)} CWU</span></td>
								<td class="n">{cwu(m.paid_in_cwu, 0)}<br /><span class="note">of {cwu(TIER_RULES[m.tier].tradingLimit, 0)}</span></td>
								<td>
									{#if m.status === 'active'}<span class="pill good">Open</span>{:else}<span class="pill warn">Paused</span><br /><span class="note">{m.paused_reason}</span>{/if}
								</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		{/if}

		{#if shown.length > 1}
			<h2>Exchange rates</h2>
			{#if live.length === 0}<p class="note">Only test currencies so far.</p>{/if}
			<CrossRates markets={shown} />
		{/if}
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

<style>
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
