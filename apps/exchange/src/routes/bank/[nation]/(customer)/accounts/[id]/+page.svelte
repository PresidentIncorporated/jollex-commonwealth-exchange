<script lang="ts">
	import { accountName } from '$lib/bank/accounts';
	import { bankTheme } from '$lib/bank/theme';
	import { money, when } from '$lib/bank/money';
	import FormModal from '$lib/components/FormModal.svelte';
	import Modal from '$lib/components/Modal.svelte';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const a = $derived(data.account);
	let q = $state('');
	const iso = (d: Date) => d.toISOString().slice(0, 10);
	const today = new Date();
	let from = $state(iso(new Date(today.getFullYear(), today.getMonth() - 1, today.getDate())));
	let to = $state(iso(today));
	let reporting = $state<(typeof data.transfers)[number] | null>(null);
	let statement = $state(false);
	const rows = $derived(
		data.transfers.filter((h) => !q || [h.other_name, h.other_number, h.note ?? '', h.ref].join(' ').toLowerCase().includes(q.toLowerCase()))
	);
</script>

<svelte:head><title>{a.number} · {t.theme.displayName}</title></svelte:head>

<div class="spread">
	<h1>{accountName(t.theme, a, data.me?.accounts ?? [])}</h1>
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
	<button type="button" class="btn small ghost" onclick={() => (statement = true)}>Download a statement</button>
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
							<button type="button" class="link" onclick={() => (reporting = h)}>Report</button>
						</td>
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
	{#if data.transfers.length === 100}
		<p><a href="?before={data.transfers[data.transfers.length - 1].id}">Older transactions →</a></p>
	{/if}
{/if}

<Modal bind:open={statement} title="Download a statement">
	<form class="st" method="GET" action="{data.base}/accounts/{a.id}/statement" data-sveltekit-reload onsubmit={() => setTimeout(() => (statement = false))}>
		<label for="from">From</label><input id="from" name="from" type="date" bind:value={from} max={to} required />
		<label for="to">To</label><input id="to" name="to" type="date" bind:value={to} min={from} required />
		<p class="muted" style="margin:12px 0">Opens in any spreadsheet app. Shows every payment between the two dates with the running balance.</p>
		<button class="btn">Download CSV</button>
	</form>
</Modal>

<FormModal open={!!reporting} onclose={() => (reporting = null)} title="Report this payment" action="?/report" submit="Send report" busyLabel="Sending…">
	{#if reporting}
		<p><b>{money(t.theme, reporting.amount, dec)}</b> {reporting.direction === 'in' ? 'from' : 'to'} {reporting.other_name}, {when(reporting.created_at, t.theme.locale)}</p>
		<input type="hidden" name="transfer" value={reporting.id} />
	{/if}
	<label>What's wrong with it? <textarea name="reason" required minlength="5" maxlength="500" placeholder="I didn't make it, wrong amount…"></textarea></label>
</FormModal>

<style>
	.st {
		padding: 4px 20px 20px;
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
</style>
