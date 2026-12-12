<script lang="ts">
	import { cwu } from '$lib/format';
	import MarketsTable from '$lib/components/MarketsTable.svelte';
	import CrossRates from '$lib/components/CrossRates.svelte';

	let { data } = $props();
	const open = $derived(data.markets.filter((m) => m.status === 'active'));
	const live = $derived(open.filter((m) => !('is_sandbox' in m && m.is_sandbox)));
	const ratesFor = $derived(live.length > 1 ? live : open);
</script>

<svelte:head><title>Exchange · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<div class="head">
			<h1>Exchange</h1>
			{#if data.isAdmin}<a class="btn ghost" href="/admin/exchange">Manage the exchange</a>{/if}
		</div>
		<p class="lede">Current exchange rates and every currency's jar.</p>
		{#if data.dbError}<p class="error">{data.dbError}</p>{/if}

		<div class="stats">
			{#if data.reserve}<div><span class="note">Left in the Reserve</span><b>{cwu(data.reserve, 0)} CWU</b></div>{/if}
			<div><span class="note">Jars open</span><b>{open.length} of {data.markets.length}</b></div>
		</div>

		<h2>Exchange rates</h2>
		{#if ratesFor.length > 1}
			{#if live.length < 2}<p class="note">Includes test currencies.</p>{/if}
			<CrossRates markets={ratesFor} />
		{:else}
			<div class="empty"><b>No rates yet</b>Rates appear once two currencies have open jars.</div>
		{/if}

		<h2>Jars</h2>
		{#if data.markets.length}
			<MarketsTable markets={data.markets} />
		{:else}
			<div class="empty"><b>No jars yet</b>The first jars open when the founding members join.</div>
		{/if}
	</div>
</section>

<style>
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
	h2 {
		margin-top: 28px;
	}
</style>
