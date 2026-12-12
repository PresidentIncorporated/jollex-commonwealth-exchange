<script lang="ts">
	import MarketsTable from '$lib/components/MarketsTable.svelte';
	import Rates from '$lib/proposal/Rates.svelte';
	import CrossRates from '$lib/components/CrossRates.svelte';
	import Deals from '$lib/proposal/Deals.svelte';
	let { data } = $props();
	const markets = $derived(data.snapshot?.markets ?? []);
</script>

<svelte:head><title>Markets · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Markets</h1>
		<p class="lede">Each member currency has one jar against the Commonwealth Unit (CWU). The price is the CWU in the jar divided by the money in the jar.</p>
		{#if data.dbError}<p class="error">{data.dbError}</p>{/if}

		{#if markets.length === 0 && !data.dbError}
			<div class="empty"><b>No currencies are trading yet</b>The first jars open when the founding members join.</div>
		{:else if markets.length}
			<MarketsTable {markets} />
		{/if}
	</div>
</section>

{#if markets.length > 1}
	<section class="band alt">
		<div class="wrap">
			<h2>Exchange rates</h2>
			<p>What one unit of each currency buys in every other currency right now.</p>
			<CrossRates {markets} />
		</div>
	</section>
{/if}

<Rates />
<Deals />
