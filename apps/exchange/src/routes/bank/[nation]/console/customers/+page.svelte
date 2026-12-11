<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money, day } from '$lib/bank/money';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const filters = [
		['', 'All'],
		['pending', 'Waiting'],
		['active', 'Active'],
		['frozen', 'Frozen'],
		['rejected', 'Declined'],
		['closed', 'Closed']
	];
</script>

<svelte:head><title>Customers · {t.theme.displayName}</title></svelte:head>

<h1>Customers</h1>
<form class="inline" method="GET">
	<div>
		<label for="q">Search name, email, ID or account number</label>
		<input id="q" name="q" value={data.q ?? ''} />
	</div>
	<input type="hidden" name="status" value={data.status ?? ''} />
	<button class="btn">Search</button>
</form>
<p class="row" style="margin:12px 0">
	{#each filters as [v, l]}
		<a class="btn small" class:ghost={(data.status ?? '') !== v} href="?status={v}{data.q ? '&q=' + encodeURIComponent(data.q) : ''}">{l}</a>
	{/each}
</p>
{#if data.customers.length === 0}
	<p class="muted">No customers match.</p>
{:else}
	<div class="scroll">
		<table>
			<thead><tr><th>Name</th><th>Email</th><th>ID</th><th>Status</th><th>Since</th><th class="n">Accounts</th><th class="n">Balance</th></tr></thead>
			<tbody>
				{#each data.customers as c}
					<tr>
						<td><a href="customers/{c.id}">{c.full_name}</a></td>
						<td>{c.email ?? ''}</td>
						<td>{c.national_id ?? ''}</td>
						<td><span class="chip" class:warn={c.status !== 'active'}>{c.status}</span></td>
						<td>{day(c.created_at, t.theme.locale)}</td>
						<td class="n">{c.accounts}</td>
						<td class="n">{money(t.theme, c.balance, dec)}</td>
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
{/if}
