<script lang="ts">
	import { label } from '@jex/core';
	import { bankTheme } from '$lib/bank/theme';
	import { money, when } from '$lib/bank/money';
	import Flash from '$lib/bank/Flash.svelte';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const a = $derived(data.account);
	let q = $state('');
	const iso = (d: Date) => d.toISOString().slice(0, 10);
	const today = new Date();
	let from = $state(iso(new Date(today.getFullYear(), today.getMonth() - 1, today.getDate())));
	let to = $state(iso(today));
	let reporting = $state<number | null>(null);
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

<Flash {form} />

<details class="panel plain statement">
	<summary><b>Download a statement</b></summary>
	<form method="GET" action="{data.base}/accounts/{a.id}/statement" data-sveltekit-reload class="row" style="margin-top:10px;align-items:flex-end">
		<div><label for="from">From</label><input id="from" name="from" type="date" bind:value={from} max={to} required /></div>
		<div><label for="to">To</label><input id="to" name="to" type="date" bind:value={to} min={from} required /></div>
		<button class="btn ghost">Download CSV</button>
	</form>
	<p class="muted" style="margin:8px 0 0;font-size:13px">Opens in any spreadsheet app. Shows every payment between the two dates with the running balance.</p>
</details>

<div class="spread">
	<h2>Transactions</h2>
	<input type="search" placeholder="Search name, number, note or reference" bind:value={q} style="max-width:340px" aria-label="Search transactions" />
</div>
{#if rows.length === 0}
	<p class="muted">Nothing here yet.</p>
{:else}
	<div class="scroll">
		<table>
			<thead><tr><th>Date</th><th>Who</th><th>Note</th><th>Reference</th><th class="n">Amount</th><th></th></tr></thead>
			<tbody>
				{#each rows as h}
					<tr>
						<td>{when(h.created_at, t.theme.locale)}</td>
						<td>{h.other_name}<br /><span class="muted mono">{h.other_number}</span></td>
						<td>{h.note ?? ''}{#if h.reversed}{' '}<span class="chip warn">reversed</span>{/if}</td>
						<td class="mono muted">{h.ref}</td>
						<td class="n" class:in={h.direction === 'in'}>{h.direction === 'in' ? '+' : '−'}{money(t.theme, h.amount, dec)}</td>
						<td class="n">
							{#if reporting !== h.id}
								<button type="button" class="link" onclick={() => (reporting = h.id)}>Report</button>
							{/if}
						</td>
					</tr>
					{#if reporting === h.id}
						<tr class="report">
							<td colspan="6">
								<form method="POST" action="?/report" class="row">
									<input type="hidden" name="transfer" value={h.id} />
									<input name="reason" required minlength="5" maxlength="500" placeholder="What's wrong with this payment? (e.g. I didn't make it, wrong amount)" style="flex:1;min-width:220px" aria-label="What's wrong with payment {h.ref}" />
									<button class="btn small">Send report</button>
									<button type="button" class="btn small ghost" onclick={() => (reporting = null)}>Cancel</button>
								</form>
							</td>
						</tr>
					{/if}
				{/each}
			</tbody>
		</table>
	</div>
	{#if data.transfers.length === 100}
		<p><a href="?before={data.transfers[data.transfers.length - 1].id}">Older transactions →</a></p>
	{/if}
{/if}

<style>
	.statement {
		margin: var(--gap, 16px) 0;
	}
	.statement summary {
		cursor: pointer;
	}
	.statement label {
		margin-top: 0;
	}
	.link {
		background: none;
		border: 0;
		padding: 0;
		color: var(--n-accent);
		cursor: pointer;
		font: inherit;
		font-size: 13px;
		text-decoration: underline;
	}
	.report td {
		background: color-mix(in srgb, var(--n-primary) 6%, transparent);
	}
</style>
