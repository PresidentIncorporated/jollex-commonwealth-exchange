<script lang="ts">
	import type { Market } from '$lib/types';
	import { crossRate, fmtRate } from '$lib/rates';
	let { markets }: { markets: Market[] } = $props();
</script>

<!-- 1 unit of the row currency = n units of the column currency, at mid prices through CWU. -->
<div class="scroll">
	<table class="cross">
		<thead>
			<tr>
				<th scope="col"><span class="note">1 of ↓ buys</span></th>
				{#each markets as to}<th scope="col" class="n">{to.code}</th>{/each}
			</tr>
		</thead>
		<tbody>
			{#each markets as from}
				<tr>
					<th scope="row">{from.code}</th>
					{#each markets as to}
						<td class="n">{from.code === to.code ? '1' : fmtRate(crossRate(from, to))}</td>
					{/each}
				</tr>
			{/each}
		</tbody>
	</table>
</div>
<p class="note foot">Mid prices through CWU, before the 0.3% fee at each jar. A big swap gets a worse rate than this because it moves the price.</p>

<style>
	.cross th,
	.cross td {
		vertical-align: middle;
	}
	.cross th[scope='row'] {
		white-space: nowrap;
		font-size: 14px;
		color: var(--ink);
	}
	/* The corner label matches the column headers. */
	.cross thead .note {
		font: inherit;
		color: var(--ink2);
	}
	.foot {
		margin: 12px 0 0;
		padding-inline: 12px;
	}
</style>
