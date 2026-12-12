<script lang="ts">
	import { TIER_RULES } from '@jex/core';
	import { cwu, formatUnits, priceInCwu, tierLabel } from '$lib/format';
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
			<div class="scroll">
				<table>
					<thead>
						<tr>
							<th>Currency</th><th>Country</th><th>Level</th><th class="n">Price (CWU)</th><th class="n">Jar</th><th class="n">Paid-in CWU</th><th class="n">Trading limit</th><th>Status</th>
						</tr>
					</thead>
					<tbody>
						{#each markets as m}
							<tr>
								<td><b>{m.code}</b> <span class="note">{m.name}</span></td>
								<td>{m.nation_name}</td>
								<td><span class="pill" class:warn={m.tier === 'suspended' || m.tier === 'probation'}>{tierLabel(m.tier)}</span></td>
								<td class="n">{priceInCwu(m.cwu_reserve, m.currency_reserve, m.decimals)}</td>
								<td class="n">{formatUnits(m.currency_reserve, m.decimals, 0)} {m.code}<br /><span class="note">{cwu(m.cwu_reserve, 0)} CWU</span></td>
								<td class="n">{cwu(m.paid_in_cwu, 0)}</td>
								<td class="n">{cwu(TIER_RULES[m.tier].tradingLimit, 0)}</td>
								<td>{#if m.status === 'active'}<span class="pill">Open</span>{:else}<span class="pill warn">Paused</span>{/if}</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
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
