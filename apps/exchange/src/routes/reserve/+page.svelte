<script lang="ts">
	import { CWU_TOTAL_SUPPLY } from '@jex/core';
	import { cwu } from '$lib/format';
	let { data } = $props();
	const c = $derived(data.snapshot?.cwu);
	const ok = $derived(c ? BigInt(c.total_micro) === CWU_TOTAL_SUPPLY : null);
	const rows = $derived(
		c
			? [
					{ label: 'Commonwealth Reserve (not yet used)', v: BigInt(c.reserve_micro) },
					{ label: 'In currency jars', v: BigInt(c.in_pools_micro) },
					{ label: 'Insurance fund', v: BigInt(c.insurance_micro) },
					{
						label: 'Elsewhere (fees, deals on hold)',
						v: BigInt(c.total_micro) - BigInt(c.reserve_micro) - BigInt(c.in_pools_micro) - BigInt(c.insurance_micro)
					}
				]
			: []
	);
	const pct = (v: bigint) => Number((v * 10000n) / CWU_TOTAL_SUPPLY) / 100;
</script>

<svelte:head><title>Reserve · JEX</title></svelte:head>

<section class="band mint">
	<div class="wrap g2" style="align-items:center">
		<div>
			<p class="cap">1,000,000,000</p>
			<p style="font-size:20px;margin:8px 0 0"><b>Commonwealth Units, ever.</b> Not one more.</p>
		</div>
		<div>
			<h1 style="font-size:clamp(28px,4vw,40px)">The Commonwealth Reserve</h1>
			<p>All one billion CWU were made once, on day one. They only leave the Reserve to start a new country's jar, and that starting amount can never be taken out again. Citizens never hold CWU.</p>
		</div>
	</div>
</section>

<section class="band">
	<div class="wrap">
		{#if data.dbError}<p class="error">{data.dbError}</p>{/if}
		{#if c}
			<p>
				Live check: the books hold <b>{cwu(c.total_micro, 6)} CWU</b>.
				{#if ok}<span class="pill">Matches the fixed supply</span>{:else}<span class="pill warn">Does not match. This should never happen.</span>{/if}
			</p>
			<div class="parts">
				{#each rows as r}
					<div class="prow">
						<span>{r.label}</span>
						<i><span style="width:{Math.max(pct(r.v), r.v > 0n ? 0.5 : 0)}%"></span></i>
						<b>{cwu(r.v, 0)}</b>
					</div>
				{/each}
			</div>
			<p class="note" style="margin-top:12px">Updated {new Date(data.snapshot!.generated_at).toUTCString()}.</p>
		{/if}
	</div>
</section>

<style>
	.parts {
		border: 2px solid var(--ink);
		border-radius: 12px;
		padding: 18px;
		max-width: 900px;
	}
	.prow {
		display: grid;
		grid-template-columns: minmax(0, 18em) minmax(0, 1fr) 9em;
		gap: 12px;
		align-items: center;
		font-size: 15px;
		padding: 6px 0;
	}
	.prow i {
		display: block;
		height: 14px;
		border-radius: 4px;
		background: var(--line);
		overflow: hidden;
	}
	.prow i span {
		display: block;
		height: 100%;
		background: var(--acc);
	}
	.prow b {
		text-align: right;
		font-variant-numeric: tabular-nums;
	}
	@media (max-width: 600px) {
		.prow {
			grid-template-columns: minmax(0, 1fr) auto;
		}
		.prow i {
			grid-column: 1 / -1;
			grid-row: 2;
		}
	}
</style>
