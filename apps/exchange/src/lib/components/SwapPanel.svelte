<script lang="ts">
	// Swap ticket. Quotes are worked out here with the same maths and rules as GET /api/v1/quote and
	// the database (@jex/core quoteLeastInput, safety rule 1, trading limits). "Start swap" posts to
	// /swap?/start, which checks the account with the receiving bank and makes the swap.
	import { enhance } from '$app/forms';
	import { page } from '$app/state';
	import { quoteLeastInput, withinTradingLimit } from '@jex/core';
	import { crossRate, fmtRate, poolOf } from '$lib/rates';
	import type { Market } from '$lib/types';

	let { markets, from = $bindable(''), to = $bindable('') }: { markets: (Market & { is_sandbox?: boolean })[]; from?: string; to?: string } = $props();

	let amount = $state('100');
	let account = $state('');
	let allowance = $state('100');
	let starting = $state(false);
	const startError = $derived((page.form as { startError?: string } | null)?.startError ?? null);
	const a = $derived(markets.find((m) => m.code === from));
	const b = $derived(markets.find((m) => m.code === to));

	function units(s: string, d: number): bigint | null {
		const m = /^(\d{1,15})(?:\.(\d+))?$/.exec(s.replace(/[,\s]/g, ''));
		if (!m || (m[2] ?? '').length > d) return null;
		return BigInt(m[1]) * 10n ** BigInt(d) + BigInt((m[2] ?? '').padEnd(d, '0') || '0');
	}
	function show(v: bigint, d: number) {
		const s = 10n ** BigInt(d);
		const frac = (v % s).toString().padStart(d, '0').replace(/0+$/, '');
		return (v / s).toLocaleString('en-GB') + (frac ? '.' + frac : '');
	}

	type Q = { error: string } | { out: string; pays: string | null; rate: number; mid: number; impact: number; capped: boolean; withinLimit: boolean };
	const q = $derived.by((): Q | null => {
		if (!a || !b) return null;
		if (a.code === b.code) return { error: 'Choose two different currencies.' };
		for (const m of [a, b]) {
			if (m.status !== 'active') return { error: `The ${m.code} jar is paused.` };
			if (m.tier === 'suspended') return { error: `${m.nation_name} is suspended.` };
		}
		const amt = units(amount, a.decimals);
		if (!amt || amt <= 0n) return { error: `Enter an amount with at most ${a.decimals} decimal places.` };
		try {
			const r = quoteLeastInput(poolOf(a), poolOf(b), amt);
			if (r.amountOut <= 0n) return { error: `No CWU can leave the ${a.code} jar yet: sellers can only take CWU that buyers paid in.` };
			const got = Number(r.amountOut) / 10 ** b.decimals;
			const paid = Number(r.from.amountIn) / 10 ** a.decimals;
			const mid = crossRate(a, b);
			return {
				out: show(r.amountOut, b.decimals),
				pays: !r.capped && r.from.amountIn < amt ? show(r.from.amountIn, a.decimals) : null,
				rate: got / paid,
				mid,
				impact: mid ? 1 - got / paid / mid : 0,
				capped: r.capped,
				withinLimit: withinTradingLimit(b.tier, r.to.pool.cwuReserve - r.to.pool.startingCwu)
			};
		} catch (e) {
			return { error: e instanceof Error ? e.message : 'That amount cannot be quoted.' };
		}
	});
	function flip() {
		[from, to] = [to, from];
	}

	// Check the payout account with the receiving bank while it's typed (half a second after the last key).
	type Check = { ok: boolean | null; message: string };
	let check = $state<Check | null>(null);
	let checking = $state(false);
	const acct = $derived(account.replace(/\s/g, '').toUpperCase());
	$effect(() => {
		const code = to, number = acct;
		check = null;
		if (!code || !number) { checking = false; return; }
		if (!/^[A-Z0-9-]{3,60}$/.test(number)) {
			checking = false;
			check = { ok: false, message: 'Account numbers use letters, digits and dashes only.' };
			return;
		}
		checking = true;
		const ctl = new AbortController();
		const t = setTimeout(async () => {
			try {
				const r = await fetch(`/swap/check-account?to=${encodeURIComponent(code)}&account=${encodeURIComponent(number)}`, { signal: ctl.signal });
				const j = (await r.json().catch(() => null)) as Check | null;
				check = j && typeof j.message === 'string' ? j : { ok: null, message: 'The account couldn\'t be checked right now.' };
			} catch (e) {
				if ((e as Error)?.name !== 'AbortError') check = { ok: null, message: 'The account couldn\'t be checked right now.' };
			} finally {
				if (!ctl.signal.aborted) checking = false;
			}
		}, 500);
		return () => { clearTimeout(t); ctl.abort(); };
	});
</script>

<div class="ticket">
	<div class="leg">
		<span class="lbl">You pay</span>
		<div class="in">
			<input aria-label="Amount to pay" inputmode="decimal" bind:value={amount} />
			<select aria-label="Pay with" bind:value={from}>
				<option value="" disabled>Currency</option>
				{#each markets as m}<option value={m.code}>{m.code}</option>{/each}
			</select>
		</div>
		{#if a}<span class="sub">{a.name} · {a.nation_name}</span>{/if}
	</div>
	<button type="button" class="flip" onclick={flip} aria-label="Swap the two currencies">⇅</button>
	<div class="leg">
		<span class="lbl">You get (estimate)</span>
		<div class="in">
			<output aria-live="polite">{q && 'out' in q ? q.out : '–'}</output>
			<select aria-label="Receive" bind:value={to}>
				<option value="" disabled>Currency</option>
				{#each markets as m}<option value={m.code}>{m.code}</option>{/each}
			</select>
		</div>
		{#if b}<span class="sub">{b.name} · {b.nation_name}</span>{/if}
	</div>

	{#if q && 'error' in q}
		<p class="msg">{q.error}</p>
	{:else if q}
		<dl>
			<dt>Rate</dt><dd>1 {a?.code} = {fmtRate(q.rate)} {b?.code}</dd>
			<dt>Mid-market</dt><dd>{fmtRate(q.mid)} {b?.code}</dd>
			<dt>Price impact</dt><dd class:bad={q.impact > 0.05}>{(q.impact * 100).toFixed(2)}%</dd>
			<dt>Fees</dt><dd>{((a?.fee_bps ?? 0) / 100).toFixed(2)}% + {((b?.fee_bps ?? 0) / 100).toFixed(2)}%</dd>
		</dl>
		{#if q.pays}<p class="msg">You'll pay <b>{q.pays} {a?.code}</b>, not {amount}. That's all {q.out} {b?.code} costs, and {b?.code} {b?.decimals ? `has ${b.decimals} decimal places` : 'only comes in whole numbers'}.</p>{/if}
		{#if q.capped}<p class="msg">The {a?.code} jar can't take that much right now. Try a smaller amount: a jar only pays out CWU buyers paid in, plus a quarter of its starting CWU.</p>{/if}
		{#if !q.withinLimit}<p class="msg">This would take {b?.code} past its trading limit, so buying it pauses.</p>{/if}
	{/if}

	<form method="POST" action="/swap?/start" class="start" use:enhance={() => {
		starting = true;
		return async ({ update }) => { await update({ reset: false }); starting = false; };
	}}>
		<input type="hidden" name="from" value={from} />
		<input type="hidden" name="to" value={to} />
		<input type="hidden" name="amount" value={amount} />
		<label>Pay the {b?.code ?? 'money'} into
			<input name="account" bind:value={account} placeholder="Your account number" title={b ? `Your account number at ${b.nation_name}'s bank` : undefined}
				autocomplete="off" spellcheck="false" required aria-invalid={check?.ok === false} aria-describedby="acct-check"
				class:good={check?.ok === true} class:bad={check?.ok === false} />
		</label>
		<label>Price can move by
			<select name="allowance" bind:value={allowance}>
				<option value="50">0.5%</option>
				<option value="100">1%</option>
				<option value="200">2%</option>
			</select>
		</label>
		<p id="acct-check" class="acct" aria-live="polite" class:ok={check?.ok === true} class:no={check?.ok === false}>
			{#if !acct}{b ? `The account at ${b.nation_name}'s bank that gets the ${b.code}.` : ''}
			{:else if checking}Checking the account with {b?.nation_name ?? 'the'}'s bank…
			{:else if check}{check.ok === true ? '✓ ' : check.ok === false ? '✗ ' : '⚠ '}{check.message}{/if}
		</p>
		{#if startError}<p class="err">{startError}</p>{/if}
		<button class="btn go" disabled={starting || !q || 'error' in q || q.capped || !q.withinLimit || !acct || checking || check?.ok !== true}>{starting ? 'Starting…' : 'Start swap'}</button>
	</form>
	<p class="fine">Next you pay the {a?.code ?? ''} into JEX's account at {a?.nation_name ?? 'the'}'s bank with a reference. When it arrives, JEX swaps and pays you. If the price moves more than you allow, you get your money back.</p>
</div>

<style>
	.ticket {
		display: grid;
		gap: 10px;
	}
	.leg {
		background: var(--panel2, var(--panel));
		border: 1px solid var(--line);
		border-radius: 12px;
		padding: 12px 14px;
		display: grid;
		gap: 6px;
	}
	.lbl,
	.sub {
		font-size: 13px;
		color: var(--ink2);
	}
	.in {
		display: flex;
		gap: 10px;
		align-items: center;
	}
	.in input,
	.in output {
		flex: 1;
		min-width: 0;
		background: transparent;
		border: 0;
		color: var(--ink);
		font: 600 24px/1.2 'Space Grotesk', sans-serif;
		font-variant-numeric: tabular-nums;
		padding: 0;
		overflow: hidden;
		text-overflow: ellipsis;
	}
	.in input:focus-visible {
		outline: none;
	}
	.in select {
		background: var(--bg);
		color: var(--ink);
		border: 1px solid var(--line);
		border-radius: 8px;
		padding: 8px 10px;
		font: 600 15px Inter, sans-serif;
	}
	.flip {
		justify-self: center;
		margin: -16px 0;
		z-index: 1;
		width: 36px;
		height: 36px;
		border-radius: 50%;
		border: 1px solid var(--line);
		background: var(--bg);
		color: var(--ink);
		cursor: pointer;
		font-size: 16px;
	}
	dl {
		display: grid;
		grid-template-columns: auto 1fr;
		gap: 4px 12px;
		margin: 4px 0 0;
		font-size: 14px;
	}
	dt {
		color: var(--ink2);
	}
	dd {
		margin: 0;
		text-align: right;
		font-variant-numeric: tabular-nums;
	}
	.bad {
		color: var(--down, #f6465d);
	}
	.msg {
		font-size: 14px;
		color: var(--ink2);
		margin: 0;
		border-left: 3px solid var(--warn);
		padding-left: 10px;
	}
	.start {
		display: grid;
		grid-template-columns: 1fr auto;
		gap: 10px;
		margin-top: 4px;
	}
	.start label {
		display: grid;
		gap: 4px;
		font-size: 13px;
		color: var(--ink2);
	}
	.start input,
	.start select {
		background: var(--bg);
		color: var(--ink);
		border: 1px solid var(--line);
		border-radius: 8px;
		padding: 9px 10px;
		font: 500 15px Inter, sans-serif;
		min-width: 0;
	}
	.start .err,
	.start .go,
	.start .acct {
		grid-column: 1 / -1;
	}
	.start input.good {
		border-color: var(--up, #0e9f6e);
	}
	.start input.bad {
		border-color: var(--down, #b42318);
	}
	.acct {
		margin: -4px 0 0;
		font-size: 13px;
		color: var(--ink2);
		min-height: 1.3em;
	}
	.acct.ok {
		color: var(--up, #0e7a54);
	}
	.acct.no {
		color: var(--down, #b42318);
	}
	.err {
		margin: 0;
		font-size: 14px;
		color: var(--down, #b42318);
	}
	.go {
		width: 100%;
		justify-content: center;
		margin-top: 4px;
	}
	.fine {
		font-size: 12px;
		color: var(--ink2);
		margin: 0;
	}
</style>
