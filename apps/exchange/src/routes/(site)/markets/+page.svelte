<script lang="ts">
	import { TIER_RULES } from '@jex/core';
	import { cwu, formatUnits, priceInCwu, tierLabel } from '$lib/format';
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

<section class="band alt">
	<div class="wrap g3">
		<div class="card"><h3>Prices move by themselves</h3><p>When people sell a currency, its jar fills up with it and the price goes down. When people buy it, the price goes up.</p></div>
		<div class="card"><h3>Starting CWU is locked</h3><p>The CWU that opened a jar can never be taken out. Sellers can only take CWU that real buyers put in.</p></div>
		<div class="card"><h3>Trading limits</h3><p>A jar can hold only so much paid-in CWU for its country's level. When it's full, buying pauses until the country moves up.</p></div>
	</div>
</section>
