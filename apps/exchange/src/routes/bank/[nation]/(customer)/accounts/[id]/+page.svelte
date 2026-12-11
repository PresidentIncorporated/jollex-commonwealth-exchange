<script lang="ts">
	import { label } from '@jex/core';
	import { bankTheme } from '$lib/bank/theme';
	import { money, when } from '$lib/bank/money';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const a = $derived(data.account);
	let q = $state('');
	const rows = $derived(
		data.transfers.filter((h) => !q || [h.other_name, h.other_number, h.note ?? '', h.ref].join(' ').toLowerCase().includes(q.toLowerCase()))
	);
</script>

<svelte:head><title>{a.number} · {t.theme.displayName}</title></svelte:head>

<div class="spread">
	<h1>{a.kind === 'savings' ? label(t.theme, 'savings', 'Savings') : label(t.theme, 'checking', 'Checking')}</h1>
	{#if a.status === 'open'}<a class="btn" href="{data.base}/send">Send money</a>{/if}
</div>
<div class="grid">
	<div class="tile"><span>Balance</span><b>{money(t.theme, a.balance, dec)}</b></div>
	<div class="tile"><span>Account number</span><b class="mono" style="font-size:18px">{a.number}</b><small>Share this to get paid</small></div>
	<div class="tile">
		<span>Status</span><b style="text-transform:capitalize">{a.status}</b>
		{#if a.status_reason && a.status !== 'open'}<small>{a.status_reason}</small>{/if}
	</div>
</div>

<div class="spread">
	<h2>Transactions</h2>
	<input type="search" placeholder="Search name, number, note or reference" bind:value={q} style="max-width:340px" aria-label="Search transactions" />
</div>
{#if rows.length === 0}
	<p class="muted">Nothing here yet.</p>
{:else}
	<div class="scroll">
		<table>
			<thead><tr><th>Date</th><th>Who</th><th>Note</th><th>Reference</th><th class="n">Amount</th></tr></thead>
			<tbody>
				{#each rows as h}
					<tr>
						<td>{when(h.created_at, t.theme.locale)}</td>
						<td>{h.other_name}<br /><span class="muted mono">{h.other_number}</span></td>
						<td>{h.note ?? ''}{#if h.reversed} <span class="chip warn">reversed</span>{/if}</td>
						<td class="mono muted">{h.ref}</td>
						<td class="n" class:in={h.direction === 'in'}>{h.direction === 'in' ? '+' : '−'}{money(t.theme, h.amount, dec)}</td>
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
	{#if data.transfers.length === 100}
		<p><a href="?before={data.transfers[data.transfers.length - 1].id}">Older transactions →</a></p>
	{/if}
{/if}
