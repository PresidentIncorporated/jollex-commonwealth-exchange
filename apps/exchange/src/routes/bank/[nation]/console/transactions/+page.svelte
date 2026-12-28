<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money, when } from '$lib/bank/money';
	import Flash from '$lib/bank/Flash.svelte';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const can = $derived(data.overview.role !== 'viewer');
	const KIND: Record<string, string> = { payment: 'Payment', staff_transfer: 'Central bank transfer', mint: 'Money created', burn: 'Money removed', reversal: 'Reversal' };
</script>

<svelte:head><title>Transactions · Console</title></svelte:head>

<h1>Transactions</h1>
<Flash {form} />
<form class="inline" method="GET">
	<div><label for="q">Search reference, account number or name</label><input id="q" name="q" value={data.q ?? ''} /></div>
	<button class="btn">Search</button>
</form>

{#if can}
	<details class="panel plain" style="margin-top:var(--gap)">
		<summary>Move money between accounts</summary>
		<form method="POST" action="?/transfer">
			<div class="grid" style="margin:0">
				<div><label for="from">From account</label><input id="from" name="from" required class="mono" value={data.overview.treasury?.number ?? ''} /></div>
				<div><label for="to">To account</label><input id="to" name="to" required class="mono" /></div>
				<div><label for="amount">Amount</label><input id="amount" name="amount" required inputmode="decimal" /></div>
			</div>
			<label for="reason">Reason (kept in the audit log)</label>
			<input id="reason" name="reason" required minlength="5" maxlength="500" />
			<p style="margin-top:10px"><button class="btn">Transfer</button></p>
		</form>
	</details>
{/if}

<div class="scroll" style="margin-top:12px">
	<table>
		<thead><tr><th>Date</th><th>Ref</th><th>Type</th><th>From</th><th>To</th><th>Note</th><th class="n">Amount</th></tr></thead>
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
						{#if x.reversed}<span class="chip warn">reversed</span>
						{:else if can && (x.kind === 'payment' || x.kind === 'staff_transfer')}
							<details>
								<summary class="muted">Reverse…</summary>
								<form method="POST" action="?/reverse" class="row" style="margin-top:6px">
									<input type="hidden" name="ref" value={x.ref} />
									<input name="reason" placeholder="Reason" required minlength="5" style="flex:1" />
									<button class="btn small danger">Reverse</button>
								</form>
							</details>
						{/if}
					</td>
					<td class="n">{money(t.theme, x.amount, dec)}</td>
				</tr>
			{/each}
		</tbody>
	</table>
</div>
{#if data.transfers.length === 100}
	<p><a href="?{data.q ? 'q=' + encodeURIComponent(data.q) + '&' : ''}before={data.transfers[99].id}">Older →</a></p>
{/if}
