<script lang="ts">
	// Swap ticket. Quotes are worked out here with the same maths and rules as GET /api/v1/quote
	// (@jex/core quoteCrossSwap, safety rule 1, trading limits). Swaps themselves aren't open yet.
	import { TIER_RULES, quoteCrossSwap, type Pool } from '@jex/core';
	import { crossRate, fmtRate } from '$lib/rates';
	import type { Market } from '$lib/types';

	let { markets, from = $bindable(''), to = $bindable('') }: { markets: (Market & { is_sandbox?: boolean })[]; from?: string; to?: string } = $props();

	let amount = $state('100');
	const a = $derived(markets.find((m) => m.code === from));
	const b = $derived(markets.find((m) => m.code === to));

	const pool = (m: Market): Pool => ({
		currencyReserve: BigInt(m.currency_reserve),
		cwuReserve: BigInt(m.cwu_reserve),
		startingCwu: BigInt(m.starting_cwu),
		feeBps: m.fee_bps
	});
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

	type Q = { error: string } | { out: string; rate: number; mid: number; impact: number; capped: boolean; withinLimit: boolean };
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
			const r = quoteCrossSwap(pool(a), pool(b), amt);
			if (r.amountOut <= 0n) return { error: `No CWU can leave the ${a.code} jar yet: sellers can only take CWU that buyers paid in.` };
			const got = Number(r.amountOut) / 10 ** b.decimals;
			const paid = Number(r.from.amountIn) / 10 ** a.decimals;
			const mid = crossRate(a, b);
			return {
				out: show(r.amountOut, b.decimals),
				rate: got / paid,
				mid,
				impact: mid ? 1 - got / paid / mid : 0,
				capped: r.capped,
				withinLimit: r.to.pool.cwuReserve - r.to.pool.startingCwu <= TIER_RULES[b.tier].tradingLimit
			};
		} catch (e) {
			return { error: e instanceof Error ? e.message : 'That amount cannot be quoted.' };
		}
	});
	function flip() {
		[from, to] = [to, from];
	}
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
		{#if q.capped}<p class="msg">Only part of the amount can be sold now: the {a?.code} jar pays out only CWU that buyers paid in.</p>{/if}
		{#if !q.withinLimit}<p class="msg">This would take {b?.code} past its trading limit, so buying it pauses.</p>{/if}
	{/if}

	<button class="btn go" type="button" disabled title="Swaps open once the Governing Council launches trading">Swaps open soon</button>
	<p class="fine">A quote, not a promise: prices move with every trade. Through CWU, both jars' fees apply.</p>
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
