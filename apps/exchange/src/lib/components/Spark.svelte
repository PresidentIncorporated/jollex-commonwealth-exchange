<script lang="ts">
	// A tiny price line for market rows. Flat when there's only one price so far.
	let { points, width = 96, height = 28 }: { points: number[]; width?: number; height?: number } = $props();
	const pts = $derived(points.length >= 2 ? points : points.length === 1 ? [points[0], points[0]] : []);
	const up = $derived(pts.length < 2 || pts[pts.length - 1] >= pts[0]);
	const d = $derived.by(() => {
		if (pts.length < 2) return '';
		const lo = Math.min(...pts), hi = Math.max(...pts), span = hi - lo || 1;
		return pts.map((p, i) => `${i ? 'L' : 'M'}${((i / (pts.length - 1)) * width).toFixed(1)},${(hi === lo ? height / 2 : height - 2 - ((p - lo) / span) * (height - 4)).toFixed(1)}`).join('');
	});
</script>

{#if d}
	<svg class="spark" class:down={!up} viewBox="0 0 {width} {height}" width={width} height={height} aria-hidden="true"><path d={d} /></svg>
{:else}
	<span class="note">–</span>
{/if}

<style>
	.spark path {
		fill: none;
		stroke: var(--up, #20c77a);
		stroke-width: 1.6;
		stroke-linejoin: round;
	}
	.spark.down path {
		stroke: var(--down, #f6465d);
	}
</style>
