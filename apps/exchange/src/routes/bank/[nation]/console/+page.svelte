<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money, when } from '$lib/bank/money';
	import Flash from '$lib/bank/Flash.svelte';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const o = $derived(data.overview);
	const can = $derived(o.role !== 'viewer');
</script>

<svelte:head><title>Console · {t.theme.displayName}</title></svelte:head>

<h1>Central bank overview</h1>
<Flash {form} />
<div class="grid">
	<div class="tile"><span>Money in circulation</span><b>{money(t.theme, o.money_supply ?? '0', dec)}</b><small>{data.site.currency!.name} created so far, minus removed</small></div>
	<div class="tile"><span>Treasury</span><b>{money(t.theme, o.treasury?.balance ?? '0', dec)}</b><small class="mono">{o.treasury?.number}</small></div>
	<div class="tile"><span>Held by customers</span><b>{money(t.theme, o.customer_money, dec)}</b><small>{o.open_accounts} open accounts</small></div>
	<div class="tile"><span>Payments, last 24 hours</span><b>{o.day.count}</b><small>{money(t.theme, o.day.volume, dec)}</small></div>
	<a class="tile" href="{data.base}/console/customers"><span>Customers</span><b>{o.customers?.active ?? 0}</b><small>{o.customers?.pending ?? 0} waiting · {o.customers?.frozen ?? 0} frozen</small></a>
</div>

<h2>Waiting for approval</h2>
{#if o.pending.length === 0}
	<p class="muted">No applications waiting.</p>
{:else}
	<div class="scroll">
		<table>
			<thead><tr><th>Name</th><th>Applied</th><th></th></tr></thead>
			<tbody>
				{#each o.pending as p}
					<tr>
						<td><a href="{data.base}/console/customers/{p.id}">{p.full_name}</a></td>
						<td>{when(p.created_at, t.theme.locale)}</td>
						<td class="n">
							{#if can}
								<form method="POST" action="?/decide" class="row" style="justify-content:flex-end">
									<input type="hidden" name="id" value={p.id} />
									<button class="btn small" name="approve" value="yes">Approve</button>
									<a class="btn small ghost" href="{data.base}/console/customers/{p.id}">Review</a>
								</form>
							{/if}
						</td>
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
{/if}
