<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money } from '$lib/bank/money';
	import Flash from '$lib/bank/Flash.svelte';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const o = $derived(data.overview);
</script>

<svelte:head><title>Money supply · Console</title></svelte:head>

<h1>Money supply</h1>
<Flash {form} />
<div class="grid">
	<div class="tile"><span>In circulation</span><b>{money(t.theme, o.money_supply ?? '0', dec)}</b></div>
	<div class="tile"><span>Treasury</span><b>{money(t.theme, o.treasury?.balance ?? '0', dec)}</b><small class="mono">{o.treasury?.number}</small></div>
	<div class="tile"><span>Held by customers</span><b>{money(t.theme, o.customer_money, dec)}</b></div>
</div>
<p>New money goes into the treasury. Pay it out from Transactions → "Move money between accounts". Removing money takes it out of the treasury.</p>
{#if o.role === 'governor'}
	<form method="POST" action="?/money" class="panel plain" style="max-width:560px">
		<h2>Create or remove money</h2>
		<label for="action">Action</label>
		<select id="action" name="action"><option value="mint">Create new money</option><option value="burn">Remove money from the treasury</option></select>
		<label for="amount">Amount ({data.site.currency!.code})</label>
		<input id="amount" name="amount" required inputmode="decimal" />
		<label for="reason">Reason (kept in the audit log for good)</label>
		<input id="reason" name="reason" required minlength="5" maxlength="500" />
		<p style="margin-top:12px"><button class="btn">Confirm</button></p>
	</form>
{:else}
	<p class="muted">Only governors can create or remove money.</p>
{/if}
