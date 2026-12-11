<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money, day, ACCOUNT_KIND } from '$lib/bank/money';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
</script>

<svelte:head><title>Accounts · Console</title></svelte:head>

<h1>Accounts</h1>
<form class="inline" method="GET">
	<div><label for="q">Search number or holder</label><input id="q" name="q" value={data.q ?? ''} /></div>
	<button class="btn">Search</button>
</form>
<div class="scroll" style="margin-top:12px">
	<table>
		<thead><tr><th>Number</th><th>Holder</th><th>Type</th><th>Status</th><th>Opened</th><th class="n">Balance</th></tr></thead>
		<tbody>
			{#each data.accounts as a}
				<tr>
					<td class="mono">{a.number}</td>
					<td>{#if a.customer_id}<a href="customers/{a.customer_id}">{a.holder}</a>{:else}<i>{a.holder}</i>{/if}</td>
					<td>{ACCOUNT_KIND[a.kind]}</td>
					<td><span class="chip" class:warn={a.status !== 'open'}>{a.status}</span></td>
					<td>{day(a.created_at, t.theme.locale)}</td>
					<td class="n">{money(t.theme, a.kind === 'issuance' ? (-BigInt(a.balance)).toString() : a.balance, dec)}</td>
				</tr>
			{/each}
		</tbody>
	</table>
</div>
<p class="muted">System accounts (treasury, money issued, JEX settlement) can't be frozen or closed. "Money issued" shows the total created.</p>
