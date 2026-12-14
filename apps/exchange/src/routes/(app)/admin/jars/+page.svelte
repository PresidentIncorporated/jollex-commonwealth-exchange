<script lang="ts">
	import { enhance } from '$app/forms';
	import { cwu, formatUnits } from '$lib/format';
	import { fmtRate, priceInCwuNumber } from '$lib/rates';

	let { data, form } = $props();
	const ex = $derived(data.exchange);
	const unlisted = $derived(data.links.filter((l) => l.currency && !l.listed));
	const ready = $derived(unlisted.filter((l) => !l.blocker));

	let jarCur = $state('');
	let jarAmount = $state('');
	let jarStart = $state('50000');
	const sel = $derived(unlisted.find((l) => l.currency === jarCur));
	const dec = $derived(sel?.decimals ?? 2);
	const startPrice = $derived.by(() => {
		const a = Number(jarAmount.replace(/,/g, ''));
		const s = Number(jarStart.replace(/,/g, ''));
		return a > 0 && s > 0 ? s / a : 0;
	});
	// What JEX's account at the bank holds, in whole units, to suggest the most the jar can take.
	const held = $derived(sel?.balance ? formatUnits(sel.balance, dec, dec) : null);

	let busy = $state('');
	const submit = (name: string) => () => {
		busy = name;
		return async ({ update }: { update: (o?: { reset?: boolean }) => Promise<void> }) => {
			await update({ reset: false });
			busy = '';
		};
	};
	const atSize = $derived(ex.markets.filter((m) => m.at_set_size));
	const traded = $derived(ex.markets.filter((m) => !m.at_set_size));
	// Change-size form: prefill with the chosen jar's current set size.
	let rsCur = $state('');
	let rsAmount = $state('');
	let rsCwu = $state('');
	const rsJar = $derived(ex.markets.find((m) => m.code === rsCur));
	function pickResize() {
		if (!rsJar) return;
		rsAmount = formatUnits(rsJar.set_currency, rsJar.decimals, 0).replace(/,/g, '');
		rsCwu = cwu(rsJar.starting_cwu, 0).replace(/,/g, '');
	}
	const msg = (name: string) => (form && 'form' in form && form.form === name ? form : null);
</script>

<svelte:head><title>Jars · Exchange admin · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Jars</h1>
		<p class="lede">A currency is listed when its jar opens. A jar can only open once the country's bank is connected and JEX's account there holds at least the amount put in. Its <b>set size</b> is what was put in; trades move it away. Every change is an entry in the <a href="/admin/ledger">ledger</a>.</p>

		<div class="scroll tbl">
			<table>
				<thead><tr><th>Jar</th><th class="n">Price (CWU)</th><th class="n">Currency</th><th class="n">CWU</th><th class="n">Set size</th><th>Trades</th><th>Status</th></tr></thead>
				<tbody>
					{#each ex.markets as m}
						<tr>
							<td><a href="/exchange/{m.code}"><b>{m.code}</b></a> <span class="note">{m.nation_name}</span>{#if m.is_sandbox} <span class="pill warn">Test</span>{/if}</td>
							<td class="n num">{fmtRate(priceInCwuNumber(m))}</td>
							<td class="n num">{formatUnits(m.currency_reserve, m.decimals, 0)}</td>
							<td class="n num">{cwu(m.cwu_reserve, 0)}</td>
							<td class="n num">{formatUnits(m.set_currency, m.decimals, 0)} {m.code}<br /><span class="note">{cwu(m.starting_cwu, 0)} CWU</span></td>
							<td>{#if m.at_set_size}<span class="pill plain">At set size</span>{:else}<span class="pill warn">Traded</span>{/if}</td>
							<td>{#if m.status === 'active'}<span class="pill good">Open</span>{:else}<span class="pill warn">Paused</span>{#if m.paused_reason}<br /><span class="note">{m.paused_reason}</span>{/if}{/if}</td>
						</tr>
					{:else}
						<tr><td colspan="7" class="note">No jars yet.</td></tr>
					{/each}
				</tbody>
			</table>
		</div>

		<h2 class="sec">Tools</h2>
		<div class="tools">
			<div class="card">
				<h2>Open a jar</h2>
				<p class="note">The currency comes from JEX's account at the country's bank; the starting CWU comes from the Reserve and can never be paid out.</p>
				{#if msg('pool')?.ok}<p class="ok">{msg('pool')?.ok}</p>{/if}
				{#if unlisted.length === 0}
					<p class="note"><b>Every country with a currency already has a jar.</b></p>
				{:else}
					<ul class="queue">
						{#each unlisted as l}
							<li>
								<b>{l.currency}</b> <span class="note">{l.name}</span>
								{#if l.blocker}<span class="why">{l.blocker}</span>{:else}<span class="pill good">Ready</span>{#if l.balance}<span class="note"> · JEX holds {formatUnits(l.balance, l.decimals ?? 2, l.decimals ?? 2)} {l.currency}</span>{/if}{/if}
							</li>
						{/each}
					</ul>
					{#if ready.length}
						<form class="form" method="POST" action="?/openPool" use:enhance={submit('pool')}>
							<label>
								Currency
								<select name="currency" bind:value={jarCur} required>
									<option value="">Choose…</option>
									{#each ready as l}<option value={l.currency}>{l.currency} · {l.name}</option>{/each}
								</select>
							</label>
							<div class="row">
								<label>Amount of {jarCur || 'currency'} <input name="amount" inputmode="decimal" bind:value={jarAmount} required /><span class="hint">{dec} decimal places{held ? ` · at most ${held}` : ''}</span></label>
								<label>Starting CWU <input name="starting_cwu" inputmode="decimal" bind:value={jarStart} required /><span class="hint">At most 1,000,000</span></label>
							</div>
							<label>Fee (basis points) <input name="fee_bps" type="number" min="0" max="1000" value="30" /><span class="hint">30 = 0.3%</span></label>
							{#if startPrice}<p class="note">Opening price: 1 {jarCur || 'unit'} = {startPrice.toLocaleString('en-GB', { maximumSignificantDigits: 6 })} CWU</p>{/if}
							{#if msg('pool')?.error}<p class="error">{msg('pool')?.error}</p>{/if}
							<div class="row"><button class="btn" disabled={busy === 'pool'}>Open jar</button></div>
						</form>
					{:else}
						<p class="note">None is ready yet. Each country's representative connects its bank and funds JEX's account first.</p>
					{/if}
				{/if}
			</div>

			<div class="card">
				<h2>Change a jar's size</h2>
				<p class="note">Only while the jar is at its set size (no trades outstanding). More currency must be in JEX's account at the bank; more CWU comes from the Reserve, less goes back to it. The CWU part is the price floor that can never be paid out.</p>
				{#if atSize.length === 0}
					<p class="note">No jar is at its set size.</p>
				{:else}
					<form class="form" method="POST" action="?/resize" use:enhance={submit('resize')}>
						<label>
							Jar
							<select name="currency" bind:value={rsCur} onchange={pickResize} required>
								<option value="">Choose…</option>
								{#each atSize as m}<option value={m.code}>{m.code} · {m.nation_name}</option>{/each}
							</select>
						</label>
						<div class="row">
							<label>{rsCur || 'Currency'} in the jar <input name="amount" inputmode="decimal" bind:value={rsAmount} required /></label>
							<label>CWU in the jar <input name="cwu" inputmode="decimal" bind:value={rsCwu} required /><span class="hint">At most 1,000,000</span></label>
						</div>
						{#if Number(rsAmount) > 0 && Number(rsCwu) > 0}<p class="note">New price: 1 {rsCur || 'unit'} = {(Number(rsCwu) / Number(rsAmount)).toLocaleString('en-GB', { maximumSignificantDigits: 6 })} CWU</p>{/if}
						<label>Reason <input name="reason" required minlength="5" maxlength="500" /></label>
						{#if msg('resize')?.error}<p class="error">{msg('resize')?.error}</p>{/if}
						{#if msg('resize')?.ok}<p class="ok">{msg('resize')?.ok}</p>{/if}
						<div class="row"><button class="btn" disabled={busy === 'resize'}>Change size</button></div>
					</form>
				{/if}

				<h2 style="margin-top:28px">Restore to set size</h2>
				<p class="note">Puts a traded jar back to exactly its set size with one adjustment entry: currency to or from JEX's account at the bank, CWU to or from the Reserve.</p>
				{#if msg('restore')?.ok}<p class="ok">{msg('restore')?.ok}</p>{/if}
				{#if traded.length === 0}
					<p class="note">Every jar is at its set size.</p>
				{:else}
					<form class="form" method="POST" action="?/restore" use:enhance={submit('restore')}>
						<label>
							Jar
							<select name="currency" required>
								{#each traded as m}<option value={m.code}>{m.code}: now {formatUnits(m.currency_reserve, m.decimals, 0)} / {cwu(m.cwu_reserve, 0)} CWU, set {formatUnits(m.set_currency, m.decimals, 0)} / {cwu(m.starting_cwu, 0)} CWU</option>{/each}
							</select>
						</label>
						<label>Reason <input name="reason" required minlength="5" maxlength="500" /></label>
						{#if msg('restore')?.error}<p class="error">{msg('restore')?.error}</p>{/if}
						<div class="row"><button class="btn" disabled={busy === 'restore'}>Restore</button></div>
					</form>
				{/if}
			</div>

			<div class="card">
				<h2>Pause or reopen</h2>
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
						<div class="row"><button class="btn ghost" disabled={busy === 'status'}>Save</button></div>
					</form>
				{/if}
			</div>
		</div>
	</div>
</section>

<style>
	.queue {
		list-style: none;
		padding: 0;
		margin: 12px 0;
		display: grid;
		gap: 6px;
	}
	.queue li {
		margin: 0;
		padding: 8px 10px;
		background: var(--panel2);
		border-radius: 8px;
		font-size: 14px;
	}
	.why {
		display: block;
		color: var(--ink2);
		font-size: 13px;
	}
	.why::first-letter {
		text-transform: uppercase;
	}
</style>
