<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money, when } from '$lib/bank/money';
	import FormModal from '$lib/components/FormModal.svelte';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const can = $derived(data.overview.role !== 'viewer');
	let moving = $state(false);
	let reverse = $state<(typeof data.transfers)[number] | null>(null);
	const KIND: Record<string, string> = { payment: 'Payment', staff_transfer: 'Central bank transfer', mint: 'Money created', burn: 'Money removed', reversal: 'Reversal' };
</script>

<svelte:head><title>Transactions · Console</title></svelte:head>

<div class="spread">
	<h1>Transactions</h1>
	{#if can}<button type="button" class="btn" onclick={() => (moving = true)}>Move money</button>{/if}
</div>
<form class="inline" method="GET">
	<div><label for="q">Search reference, account number or name</label><input id="q" name="q" value={data.q ?? ''} /></div>
	<button class="btn">Search</button>
</form>

<div class="scroll" style="margin-top:12px">
	<table>
		<thead><tr><th>Date</th><th>Ref</th><th>Type</th><th>From</th><th>To</th><th>Note</th><th class="n">Amount</th>{#if can}<th></th>{/if}</tr></thead>
		<tbody>
			{#each data.transfers as x}
				<tr>
					<td>{when(x.created_at, t.theme.locale)}</td>
					<td class="mono">{x.ref}</td>
					<td>{KIND[x.kind] ?? x.kind}{#if x.reverses}<br /><span class="muted">of {x.reverses}</span>{/if}</td>
					<!-- Created/removed money has no account on the other side: "Money issued" is only a running total. -->
					<td>{#if x.kind === 'mint'}New money{:else}{x.from_name}<br /><span class="mono muted">{x.from_number}</span>{/if}</td>
					<td>{#if x.kind === 'burn'}Removed from circulation{:else}{x.to_name}<br /><span class="mono muted">{x.to_number}</span>{/if}</td>
					<td>
						{x.note ?? ''}
						{#if x.reversed}<span class="chip warn">reversed</span>{/if}
					</td>
					<td class="n">{money(t.theme, x.amount, dec)}</td>
					{#if can}
						<td class="n">
							{#if !x.reversed && (x.kind === 'payment' || x.kind === 'staff_transfer')}<button type="button" class="btn small ghost" onclick={() => (reverse = x)}>Reverse</button>{/if}
						</td>
					{/if}
				</tr>
			{/each}
		</tbody>
	</table>
</div>
{#if data.transfers.length === 100}
	<p><a href="?{data.q ? 'q=' + encodeURIComponent(data.q) + '&' : ''}before={data.transfers[99].id}">Older →</a></p>
{/if}

<FormModal bind:open={moving} title="Move money between accounts" action="?/transfer" submit="Transfer" busyLabel="Sending…">
	<label>From account <input name="from" required class="mono" value={data.overview.treasury?.number ?? ''} autocomplete="off" /></label>
	<label>To account <input name="to" required class="mono" autocomplete="off" /></label>
	<label>Amount ({data.site.currency!.code}) <input name="amount" required inputmode="decimal" autocomplete="off" /></label>
	<label>Reason <input name="reason" required minlength="5" maxlength="500" /><span class="hint">Kept in the audit log.</span></label>
</FormModal>

<FormModal open={!!reverse} onclose={() => (reverse = null)} title="Reverse this payment?" action="?/reverse" submit="Reverse" busyLabel="Reversing…" danger>
	{#if reverse}
		<p><b>{money(t.theme, reverse.amount, dec)}</b> goes back from {reverse.to_name} to {reverse.from_name} (<span class="mono">{reverse.ref}</span>).</p>
		<input type="hidden" name="ref" value={reverse.ref} />
	{/if}
	<label>Reason <input name="reason" required minlength="5" /></label>
</FormModal>
