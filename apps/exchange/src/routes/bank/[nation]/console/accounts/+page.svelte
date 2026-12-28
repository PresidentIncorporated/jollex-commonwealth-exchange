<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money, day, ACCOUNT_KIND } from '$lib/bank/money';
	import type { BankAccount } from '$lib/bank/types';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const o = $derived(data.overview);
	// "issuance" is a bookkeeping counter (total created), not money anyone holds: shown as a figure, never as an account.
	const customers = $derived(data.accounts.filter((a) => a.customer_id));
	const own = $derived(data.accounts.filter((a) => !a.customer_id && a.kind !== 'issuance'));
</script>

<svelte:head><title>Accounts · Console</title></svelte:head>

{#snippet table(rows: BankAccount[])}
	<div class="scroll">
		<table>
			<thead><tr><th>Number</th><th>Holder</th><th>Type</th><th>Status</th><th>Opened</th><th class="n">Balance</th></tr></thead>
			<tbody>
				{#each rows as a}
					<tr>
						<td class="mono">{a.number}</td>
						<td>{#if a.customer_id}<a href="customers/{a.customer_id}">{a.holder}</a>{:else}{a.holder}{/if}</td>
						<td>{ACCOUNT_KIND[a.kind]}</td>
						<td><span class="chip" class:warn={a.status !== 'open'}>{a.status}</span></td>
						<td>{day(a.created_at, t.theme.locale)}</td>
						<td class="n">{money(t.theme, a.balance, dec)}</td>
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
{/snippet}

<h1>Accounts</h1>
<div class="grid">
	<div class="tile"><span>Total money created</span><b>{money(t.theme, o.money_supply ?? '0', dec)}</b><small>Created minus removed. This is a running total, not an account; the money itself is in the accounts below.</small></div>
</div>
<form class="inline" method="GET">
	<div><label for="q">Search number or holder</label><input id="q" name="q" value={data.q ?? ''} /></div>
	<button class="btn">Search</button>
</form>

<h2 style="margin-top:28px">Customer accounts</h2>
{#if customers.length}
	{@render table(customers)}
{:else}
	<p class="muted">{data.q ? 'No customer accounts match your search.' : 'No customer accounts yet.'}</p>
{/if}

{#if own.length}
	<h2 style="margin-top:28px">The bank's own accounts</h2>
	<p class="muted">New money goes into the treasury first. Pay it out from Transactions. These accounts can't be frozen or closed.</p>
	{@render table(own)}
{/if}
