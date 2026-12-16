<script lang="ts">
	import { TIER_RULES } from '@jex/core';
	import { cwu, formatUnits, priceInCwu, tierLabel } from '$lib/format';
	import type { Market } from '$lib/types';
	let { markets }: { markets: (Market & { is_sandbox?: boolean; paused_reason?: string | null })[] } = $props();
</script>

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
					<td><b>{m.code}</b> <span class="note">{m.name}</span>{#if m.is_sandbox}{' '}<span class="pill warn">Test</span>{/if}</td>
					<td>{m.nation_name}</td>
					<td><span class="pill" class:warn={m.tier === 'suspended' || m.tier === 'probation'}>{tierLabel(m.tier)}</span></td>
					<td class="n">{priceInCwu(m.cwu_reserve, m.currency_reserve, m.decimals)}</td>
					<td class="n">{formatUnits(m.currency_reserve, m.decimals, 0)} {m.code}<br /><span class="note">{cwu(m.cwu_reserve, 0)} CWU</span></td>
					<td class="n">{cwu(m.paid_in_cwu, 0)}</td>
					<td class="n">{cwu(TIER_RULES[m.tier].tradingLimit, 0)}</td>
					<td>
						{#if m.status === 'active'}<span class="pill good">Open</span>{:else}<span class="pill warn">Paused</span>{#if m.paused_reason}<br /><span class="note">{m.paused_reason}</span>{/if}{/if}
					</td>
				</tr>
			{/each}
		</tbody>
	</table>
</div>
