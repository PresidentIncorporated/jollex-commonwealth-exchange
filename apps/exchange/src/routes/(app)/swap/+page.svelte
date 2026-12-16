<script lang="ts">
	import { page } from '$app/state';
	import { afterNavigate, replaceState } from '$app/navigation';
	import SwapPanel from '$lib/components/SwapPanel.svelte';
	import CrossRates from '$lib/components/CrossRates.svelte';
	import { fmtRate } from '$lib/rates';

	let { data } = $props();
	const codes = $derived(data.markets.map((m) => m.code));
	const want = (k: string) => (page.url.searchParams.get(k) ?? '').toUpperCase();
	let from = $state('');
	let to = $state('');
	$effect.pre(() => {
		if (!from) from = codes.includes(want('from')) ? want('from') : (codes[0] ?? '');
		if (!to) to = codes.includes(want('to')) && want('to') !== from ? want('to') : (codes.find((c) => c !== from) ?? '');
	});
	// Keep the address in step so a quote can be shared or bookmarked
	// (only once the router has started; calling replaceState during hydration throws).
	let routerReady = $state(false);
	afterNavigate(() => (routerReady = true));
	$effect(() => {
		if (routerReady && from && to) {
			const u = new URL(page.url);
			u.searchParams.set('from', from);
			u.searchParams.set('to', to);
			if (u.search !== page.url.search) replaceState(u, {});
		}
	});
	const tick = $derived(new Map(data.tickers.map((t) => [t.code, t])));
</script>

<svelte:head><title>Swap · JEX</title></svelte:head>

<section class="band">
	<div class="wrap grid">
		<div>
			<h1>Swap</h1>
			<p class="lede">Change one member currency into another. Every swap goes through CWU: you sell into one jar and buy from the other.</p>
			{#if data.dbError}<p class="error">{data.dbError}</p>{/if}
			{#if data.markets.length < 2}
				<div class="empty"><b>Not enough open markets</b>Swaps need at least two currencies with open jars.</div>
			{:else}
				<div class="panel"><SwapPanel markets={data.markets} bind:from bind:to /></div>
			{/if}
		</div>
		<div>
			<h2>Prices now</h2>
			<div class="panel list">
				{#each data.markets as m}
					{@const t = tick.get(m.code)}
					<a href="/exchange/{m.code}">
						<span><b>{m.code}</b> <span class="note">{m.nation_name}</span></span>
						<span class="num">{t ? fmtRate(t.price) : '–'} <span class="note">CWU</span></span>
						<span class="num" class:up={(t?.change_24h ?? 0) > 0} class:down={(t?.change_24h ?? 0) < 0}>{t ? `${t.change_24h > 0 ? '+' : ''}${t.change_24h.toFixed(2)}%` : ''}</span>
					</a>
				{/each}
			</div>
			{#if data.markets.length > 1}
				<h2>Cross rates</h2>
				<div class="panel pad"><CrossRates markets={data.markets} /></div>
			{/if}
		</div>
	</div>
</section>

<style>
	.grid {
		display: grid;
		grid-template-columns: minmax(0, 460px) minmax(0, 1fr);
		gap: 32px;
		align-items: start;
	}
	.panel {
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
		padding: 16px;
	}
	.panel.pad {
		padding: 8px 12px;
	}
	.list {
		padding: 4px;
		display: grid;
	}
	.list a {
		display: grid;
		grid-template-columns: 1fr auto 80px;
		gap: 12px;
		padding: 10px 12px;
		border-radius: 8px;
		color: var(--ink);
		text-decoration: none;
		text-align: right;
	}
	.list a > span:first-child {
		text-align: left;
	}
	.list a:hover {
		background: var(--panel2);
	}
	h2 {
		margin-top: 0;
	}
	h2 + .panel {
		margin-bottom: 24px;
	}
	@media (max-width: 860px) {
		.grid {
			grid-template-columns: minmax(0, 1fr);
		}
	}
</style>
