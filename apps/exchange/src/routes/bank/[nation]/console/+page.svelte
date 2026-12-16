<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money, when } from '$lib/bank/money';
	import Flash from '$lib/bank/Flash.svelte';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const o = $derived(data.overview);
	const can = $derived(o.role !== 'viewer');
	const i = $derived(data.insights);
	const waiting = $derived(i.queues.requests + i.queues.flags + i.queues.alerts);
	const c = $derived(`${data.base}/console`);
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
	<div class="tile"><span>Payments, last 7 days</span><b>{i.week.count}</b><small>{money(t.theme, i.week.volume, dec)}</small></div>
	<a class="tile" href="{c}/requests" class:hot={waiting > 0}>
		<span>Needs a decision</span><b>{waiting}</b>
		<small>{i.queues.requests} requests · {i.queues.flags} reports · {i.queues.alerts} alerts</small>
	</a>
	<a class="tile" href="{c}/cards"><span>Cards in use</span><b>{i.cards}</b><small>Debit cards, active</small></a>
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

<div class="cols">
	<section>
		<h2>Busiest accounts, last 7 days</h2>
		{#if i.movers.length === 0}
			<p class="muted">No customer payments this week.</p>
		{:else}
			<table>
				<thead><tr><th>Holder</th><th class="n">In</th><th class="n">Out</th></tr></thead>
				<tbody>
					{#each i.movers as x}
						<tr>
							<td><a href="{c}/customers/{x.customer_id}">{x.holder}</a><br /><span class="mono muted">{x.account}</span></td>
							<td class="n in">+{money(t.theme, x.in, dec)}</td>
							<td class="n">−{money(t.theme, x.out, dec)}</td>
						</tr>
					{/each}
				</tbody>
			</table>
		{/if}
	</section>
	<section>
		<h2>Largest balances</h2>
		{#if i.largest.length === 0}
			<p class="muted">No customer accounts yet.</p>
		{:else}
			<table>
				<thead><tr><th>Holder</th><th class="n">Balance</th></tr></thead>
				<tbody>
					{#each i.largest as x}
						<tr>
							<td><a href="{c}/customers/{x.customer_id}">{x.holder}</a><br /><span class="mono muted">{x.account}</span></td>
							<td class="n">{money(t.theme, x.balance, dec)}</td>
						</tr>
					{/each}
				</tbody>
			</table>
		{/if}
	</section>
</div>

{#if i.frozen.length}
	<h2>Frozen accounts</h2>
	<div class="scroll">
		<table>
			<thead><tr><th>Holder</th><th>Account</th><th>Reason</th></tr></thead>
			<tbody>
				{#each i.frozen as x}
					<tr>
						<td><a href="{c}/customers/{x.customer_id}">{x.holder}</a></td>
						<td class="mono">{x.account}</td>
						<td class="muted">{x.reason ?? ''}</td>
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
{/if}

<style>
	.cols {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));
		gap: 0 var(--gap, 16px);
	}
	.cols table {
		width: 100%;
	}
	.hot {
		outline: 2px solid var(--n-accent);
	}
</style>
