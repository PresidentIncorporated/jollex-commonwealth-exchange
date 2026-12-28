<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money, when, requestLabel } from '$lib/bank/money';
	import FormModal from '$lib/components/FormModal.svelte';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const q = $derived(data.queues);
	const can = $derived(data.overview.role !== 'viewer');
	const c = $derived(`${data.base}/console`);
	let decide = $state<{ r: (typeof q.requests)[number]; yes: boolean } | null>(null);
	let answer = $state<(typeof q.flags)[number] | null>(null);
	const KIND: Record<string, string> = { open_account: 'Another account', close_account: 'Close an account', card: 'Debit card' };
</script>

<svelte:head><title>Requests · Console</title></svelte:head>

<h1>Requests and reports</h1>

<h2>Customer requests <span class="chip">{q.requests.length}</span></h2>
{#if q.requests.length === 0}
	<p class="muted">Nothing waiting. Customers ask for cards, extra accounts and account closures from their Cards & requests page.</p>
{:else}
	<div class="scroll">
		<table>
			<thead><tr><th>Asked</th><th>Customer</th><th>Request</th>{#if can}<th>Decide</th>{/if}</tr></thead>
			<tbody>
				{#each q.requests as r (r.id)}
					<tr>
						<td>{when(r.created_at, t.theme.locale)}</td>
						<td><a href="{c}/customers/{r.customer_id}">{r.customer}</a></td>
						<td>
							{requestLabel(r)}
							{#if r.kind === 'close_account' && r.balance !== null}<br /><span class="muted">Balance {money(t.theme, r.balance, dec)}{r.balance !== '0' ? ' (must be empty to close)' : ''}</span>{/if}
							{#if r.kind === 'card'}<br /><span class="muted">{r.cards} card{r.cards === 1 ? '' : 's'} on this account already (max 3)</span>{/if}
							{#if r.note}<br /><i>“{r.note}”</i>{/if}
						</td>
						{#if can}
							<td>
								<div class="row">
									<button type="button" class="btn small" onclick={() => (decide = { r, yes: true })}>Approve</button>
									<button type="button" class="btn small ghost" onclick={() => (decide = { r, yes: false })}>Decline</button>
								</div>
							</td>
						{/if}
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
{/if}

<h2>Reported payments <span class="chip" class:warn={q.flags.length > 0}>{q.flags.length}</span></h2>
{#if q.flags.length === 0}
	<p class="muted">No open reports. Customers can report any payment on their accounts.</p>
{:else}
	{#each q.flags as f (f.id)}
		<div class="panel plain flag">
			<div class="spread">
				<b><a href="{c}/customers/{f.customer_id}">{f.customer}</a> reported <a class="mono" href="{c}/transactions?q={f.ref}">{f.ref}</a></b>
				<span class="muted">{when(f.created_at, t.theme.locale)}</span>
			</div>
			<p class="reason">“{f.reason}”</p>
			<dl>
				<dt>Amount</dt><dd>{money(t.theme, f.amount, dec)}{#if f.reversed}{' '}<span class="chip warn">reversed</span>{/if}</dd>
				<dt>From</dt><dd>{f.from_name} <span class="mono muted">{f.from_number}</span></dd>
				<dt>To</dt><dd>{f.to_name} <span class="mono muted">{f.to_number}</span></dd>
				<dt>Paid</dt><dd>{when(f.paid_at, t.theme.locale)}{#if f.note}{' '}· “{f.note}”{/if}</dd>
			</dl>
			{#if can}
				<button type="button" class="btn small" onclick={() => (answer = f)}>Answer and close</button>
				<p class="muted hint">To undo the payment, reverse it on <a href="{c}/transactions?q={f.ref}">Transactions</a> first, then answer here.</p>
			{/if}
		</div>
	{/each}
{/if}

{#if q.recent.length}
	<h2>Decided in the last 30 days</h2>
	<div class="scroll">
		<table>
			<thead><tr><th>When</th><th>Customer</th><th>What</th><th>Outcome</th></tr></thead>
			<tbody>
				{#each q.recent as x}
					<tr>
						<td>{when(x.at, t.theme.locale)}</td>
						<td>{x.customer}</td>
						<td>{x.what === 'report' ? 'Reported payment' : KIND[x.kind] ?? x.kind}</td>
						<td><span class="chip" class:warn={x.status === 'declined'}>{x.status}</span>{#if x.note} <span class="muted">{x.note}</span>{/if}</td>
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
{/if}

{#if decide}
	<FormModal open onclose={() => (decide = null)} title={decide.yes ? 'Approve this request?' : 'Decline this request?'} action="?/requestDecide" submit={decide.yes ? 'Approve' : 'Decline'} danger={!decide.yes}>
		<p><b>{decide.r.customer}</b>: {requestLabel(decide.r)}</p>
		<input type="hidden" name="id" value={decide.r.id} />
		<input type="hidden" name="kind" value={decide.r.kind} />
		<input type="hidden" name="approve" value={decide.yes ? 'yes' : 'no'} />
		<label>Note <input name="note" maxlength="500" required={!decide.yes} /><span class="hint">The customer sees it.{decide.yes ? ' Optional.' : ''}</span></label>
	</FormModal>
{/if}

<FormModal open={!!answer} onclose={() => (answer = null)} title="Answer {answer?.customer ?? ''}" action="?/flagResolve" submit="Answer and close">
	<p>“{answer?.reason}”</p>
	<input type="hidden" name="id" value={answer?.id} />
	<label>Your answer <textarea name="resolution" required minlength="5" maxlength="500"></textarea><span class="hint">What you found and what you did. The customer sees it.</span></label>
</FormModal>

<style>
	.flag {
		margin-bottom: 12px;
	}
	.reason {
		font-size: 15px;
		margin: 6px 0 10px;
	}
	dl {
		display: grid;
		grid-template-columns: max-content 1fr;
		gap: 4px 14px;
		margin: 0 0 12px;
	}
	dt {
		font-weight: 600;
	}
	dd {
		margin: 0;
	}
	.hint {
		font-size: 13px;
		margin: 6px 0 0;
	}
</style>
