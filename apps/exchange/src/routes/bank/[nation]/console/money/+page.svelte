<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money } from '$lib/bank/money';
	import FormModal from '$lib/components/FormModal.svelte';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const o = $derived(data.overview);
	let act = $state<'' | 'mint' | 'burn'>('');
</script>

<svelte:head><title>Money supply · Console</title></svelte:head>

<h1>Money supply</h1>
<div class="grid">
	<div class="tile"><span>In circulation</span><b>{money(t.theme, o.money_supply ?? '0', dec)}</b></div>
	<div class="tile"><span>Treasury</span><b>{money(t.theme, o.treasury?.balance ?? '0', dec)}</b><small class="mono">{o.treasury?.number}</small></div>
	<div class="tile"><span>Held by customers</span><b>{money(t.theme, o.customer_money, dec)}</b></div>
</div>
<p>New money goes into the treasury. Pay it out from Transactions → "Move money". Removing money takes it out of the treasury.</p>
{#if o.role === 'governor'}
	<div class="row">
		<button type="button" class="btn" onclick={() => (act = 'mint')}>Create money</button>
		<button type="button" class="btn ghost" onclick={() => (act = 'burn')}>Remove money</button>
	</div>
{:else}
	<p class="muted">Only governors can create or remove money.</p>
{/if}

{#if act}
	<FormModal open onclose={() => (act = '')} title={act === 'mint' ? 'Create money' : 'Remove money'} action="?/money" submit={act === 'mint' ? 'Create money' : 'Remove money'} danger={act === 'burn'}>
		<p>{act === 'mint' ? 'The new money goes into the treasury.' : `It comes out of the treasury, which holds ${money(t.theme, o.treasury?.balance ?? '0', dec)}.`}</p>
		<input type="hidden" name="action" value={act} />
		<label>Amount ({data.site.currency!.code}) <input name="amount" required inputmode="decimal" autocomplete="off" /></label>
		<label>Reason <input name="reason" required minlength="5" maxlength="500" /><span class="hint">Kept in the audit log for good.</span></label>
	</FormModal>
{/if}
