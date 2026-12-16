<script lang="ts">
	// Price of one unit in CWU over time. points = [[ms, price], …], oldest first.
	// The line is carried forward to "now", so a jar with no trades yet shows a flat line.
	import { fmtRate } from '$lib/rates';

	let { points, code }: { points: [number, number][]; code: string } = $props();

	const RANGES = [
		['24H', 864e5],
		['7D', 7 * 864e5],
		['30D', 30 * 864e5],
		['All', Infinity]
	] as const;
	let range = $state<(typeof RANGES)[number][0]>('All');
	let hover = $state<number | null>(null);

	const W = 800, H = 280, PAD_L = 8, PAD_R = 72, PAD_T = 16, PAD_B = 28;
	const now = Date.now();

	const series = $derived.by(() => {
		if (!points.length) return [] as [number, number][];
		const span = RANGES.find((r) => r[0] === range)![1];
		const from = span === Infinity ? points[0][0] : now - span;
		const before = points.filter((p) => p[0] < from).at(-1);
		const inside = points.filter((p) => p[0] >= from);
		const s: [number, number][] = [...(before ? [[from, before[1]] as [number, number]] : []), ...inside];
		const last = s.at(-1) ?? points.at(-1)!;
		if (last[0] < now) s.push([now, last[1]]);
		return s.length === 1 ? [[from, s[0][1]], s[0]] : s;
	});
	const lo = $derived(series.length ? Math.min(...series.map((p) => p[1])) : 0);
	const hi = $derived(series.length ? Math.max(...series.map((p) => p[1])) : 1);
	// Show at least a 1% band so a tiny move doesn't fill the chart like a crash.
	const pad = $derived(Math.max((hi - lo) * 0.1, (Math.abs(hi) * 0.01 - (hi - lo)) / 2) || 1);
	const y0 = $derived(lo - pad), y1 = $derived(hi + pad);
	const t0 = $derived(series[0]?.[0] ?? now), t1 = $derived(series.at(-1)?.[0] ?? now);
	const x = (t: number) => PAD_L + ((t - t0) / (t1 - t0 || 1)) * (W - PAD_L - PAD_R);
	const y = (v: number) => PAD_T + (1 - (v - y0) / (y1 - y0 || 1)) * (H - PAD_T - PAD_B);
	// Step line: the price holds until the next trade.
	const line = $derived(series.map((p, i) => (i ? `H${x(p[0]).toFixed(1)}V${y(p[1]).toFixed(1)}` : `M${x(p[0]).toFixed(1)},${y(p[1]).toFixed(1)}`)).join(''));
	const area = $derived(series.length ? `${line}V${H - PAD_B}H${x(t0).toFixed(1)}Z` : '');
	const up = $derived(series.length < 2 || series.at(-1)![1] >= series[0][1]);
	const ticks = $derived([0, 0.5, 1].map((f) => y0 + (y1 - y0) * f));
	// Rounded labels can repeat (1, 1, 1): show each one once.
	const tickLabels = $derived(ticks.map((t, i) => (ticks.slice(0, i).some((u) => fmtRate(u) === fmtRate(t)) ? '' : fmtRate(t))));
	const when = (t: number) => new Date(t).toLocaleString('en-GB', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });

	function move(e: PointerEvent) {
		const svg = e.currentTarget as SVGSVGElement;
		const r = svg.getBoundingClientRect();
		const t = t0 + (((e.clientX - r.left) / r.width) * W - PAD_L) / (W - PAD_L - PAD_R) * (t1 - t0);
		let idx = 0;
		for (let i = 0; i < series.length; i++) if (series[i][0] <= t) idx = i;
		hover = idx;
	}
	const hp = $derived(hover === null ? null : series[hover]);
</script>

<div class="chart">
	<div class="ranges" role="group" aria-label="Time range">
		{#each RANGES as [r]}<button type="button" class:on={range === r} onclick={() => (range = r)}>{r}</button>{/each}
		<span class="read">{#if hp}{when(hp[0])} · <b>{fmtRate(hp[1])} CWU</b>{:else}1 {code} in CWU{/if}</span>
	</div>
	{#if series.length}
		<svg viewBox="0 0 {W} {H}" class:down={!up} role="img" aria-label="Price of {code} in CWU" onpointermove={move} onpointerleave={() => (hover = null)}>
			{#each ticks as t, i}
				<line class="grid" x1={PAD_L} x2={W - PAD_R} y1={y(t)} y2={y(t)} />
				{#if tickLabels[i]}<text class="ax" x={W - PAD_R + 8} y={y(t) + 4}>{tickLabels[i]}</text>{/if}
			{/each}
			<text class="ax" x={PAD_L} y={H - 8}>{when(t0)}</text>
			<text class="ax" x={W - PAD_R} y={H - 8} text-anchor="end">Now</text>
			<path class="area" d={area} />
			<path class="line" d={line} />
			{#if hp}
				<line class="cross" x1={x(hp[0])} x2={x(hp[0])} y1={PAD_T} y2={H - PAD_B} />
				<circle class="dot" cx={x(hp[0])} cy={y(hp[1])} r="4" />
			{/if}
		</svg>
	{:else}
		<div class="empty"><b>No price yet</b>The chart starts when the jar opens.</div>
	{/if}
</div>

<style>
	.chart {
		display: grid;
		gap: 8px;
	}
	.ranges {
		display: flex;
		gap: 4px;
		align-items: center;
		flex-wrap: wrap;
	}
	.ranges button {
		background: transparent;
		border: 1px solid transparent;
		color: var(--ink2);
		border-radius: 6px;
		padding: 4px 10px;
		font: 600 13px Inter, sans-serif;
		cursor: pointer;
	}
	.ranges button.on {
		background: var(--panel2, var(--panel));
		color: var(--ink);
		border-color: var(--line);
	}
	.read {
		margin-left: auto;
		font-size: 13px;
		color: var(--ink2);
		font-variant-numeric: tabular-nums;
	}
	.read b {
		color: var(--ink);
	}
	svg {
		width: 100%;
		height: auto;
		display: block;
		touch-action: none;
	}
	.grid {
		stroke: var(--line);
		stroke-dasharray: 2 4;
	}
	.ax {
		fill: var(--ink2);
		font: 11px Inter, sans-serif;
		font-variant-numeric: tabular-nums;
	}
	.line {
		fill: none;
		stroke: var(--up, #20c77a);
		stroke-width: 2;
	}
	.area {
		fill: color-mix(in srgb, var(--up, #20c77a) 14%, transparent);
	}
	svg.down .line {
		stroke: var(--down, #f6465d);
	}
	svg.down .area {
		fill: color-mix(in srgb, var(--down, #f6465d) 14%, transparent);
	}
	.cross {
		stroke: var(--ink2);
		stroke-dasharray: 3 3;
	}
	.dot {
		fill: var(--ink);
	}
</style>
