<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money, when, day, ACCOUNT_KIND, requestLabel } from '$lib/bank/money';
	import FormModal from '$lib/components/FormModal.svelte';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const c = $derived(data.customer);
	const can = $derived(data.overview.role !== 'viewer');
	let decide = $state<'' | 'yes' | 'no'>('');
	let opening = $state(false);
	let issuing = $state(false);
	const openAccounts = $derived(data.accounts.filter((a) => a.status === 'open'));
	type To = 'frozen' | 'active' | 'cancelled';
	let card = $state<{ k: (typeof data.services.cards)[number]; to: To } | null>(null);
	let account = $state<{ a: (typeof data.accounts)[number]; to: 'open' | 'frozen' | 'closed' } | null>(null);
	let status = $state<'' | 'active' | 'frozen' | 'closed'>('');
</script>

<svelte:head><title>{c.full_name} · Console</title></svelte:head>

<p><a href="../customers">← Customers</a></p>
<div class="spread">
	<h1>{c.full_name}</h1>
	<span class="chip" class:warn={c.status !== 'active'}>{c.status}</span>
	{#if can && c.status !== 'pending' && c.status !== 'rejected'}
		<div class="row acts">
			{#if c.status !== 'active'}<button type="button" class="btn small ghost" onclick={() => (status = 'active')}>Make active</button>{/if}
			{#if c.status === 'active'}<button type="button" class="btn small ghost" onclick={() => (status = 'frozen')}>Freeze customer</button>{/if}
			{#if c.status !== 'closed'}<button type="button" class="btn small ghost" onclick={() => (status = 'closed')}>Close customer</button>{/if}
		</div>
	{/if}
</div>
<div class="panel">
	<p><b>Email:</b> {c.email ?? '–'} · <b>ID:</b> {c.national_id ?? '–'} · <b>Applied:</b> {when(c.created_at, t.theme.locale)}</p>
	{#if c.status_note}<p class="muted">Note: {c.status_note}</p>{/if}
</div>

{#if can && c.status === 'pending'}
	<div class="panel plain">
		<h2>Decide application</h2>
		<p class="muted">Check the name and ID against your country's records. Approving opens a checking account.</p>
		<p class="row">
			<button type="button" class="btn" onclick={() => (decide = 'yes')}>Approve</button>
			<button type="button" class="btn danger" onclick={() => (decide = 'no')}>Decline</button>
		</p>
	</div>
{/if}

{#if c.status !== 'pending' && c.status !== 'rejected'}
	<div class="spread top">
		<h2>Accounts</h2>
		{#if can && c.status === 'active'}<button type="button" class="btn small" onclick={() => (opening = true)}>Open an account</button>{/if}
	</div>
	<div class="scroll">
		<table>
			<thead><tr><th>Number</th><th>Type</th><th>Status</th><th class="n">Balance</th>{#if can}<th>Change</th>{/if}</tr></thead>
			<tbody>
				{#each data.accounts as a}
					<tr>
						<td class="mono">{a.number}</td>
						<td>{ACCOUNT_KIND[a.kind]}</td>
						<td><span class="chip" class:warn={a.status !== 'open'}>{a.status}</span>{#if a.status_reason}<br /><span class="muted">{a.status_reason}</span>{/if}</td>
						<td class="n">{money(t.theme, a.balance, dec)}</td>
						{#if can}
							<td>
								<div class="row">
									{#if a.status !== 'open'}<button type="button" class="btn small ghost" onclick={() => (account = { a, to: 'open' })}>{a.status === 'closed' ? 'Restore' : 'Unfreeze'}</button>{/if}
									{#if a.status === 'open'}<button type="button" class="btn small ghost" onclick={() => (account = { a, to: 'frozen' })}>Freeze</button>{/if}
									{#if a.status !== 'closed'}<button type="button" class="btn small ghost" onclick={() => (account = { a, to: 'closed' })}>Close</button>{/if}
								</div>
							</td>
						{/if}
					</tr>
				{/each}
			</tbody>
		</table>
	</div>

	<div class="spread top">
		<h2>Cards</h2>
		{#if can && c.status === 'active' && openAccounts.length}<button type="button" class="btn small" onclick={() => (issuing = true)}>Issue a card</button>{/if}
	</div>
	{#if data.services.cards.length === 0}
		<p class="muted">No cards.</p>
	{:else}
		<div class="scroll">
			<table>
				<thead><tr><th>Card</th><th>Account</th><th>Status</th>{#if can}<th>Change</th>{/if}</tr></thead>
				<tbody>
					{#each data.services.cards as k (k.id)}
						<tr>
							<td><span class="mono">•••• {k.last4}</span><br /><span class="muted nowrap">exp {k.expires} · issued {day(k.created_at, t.theme.locale)}</span></td>
							<td class="mono">{k.account}</td>
							<td><span class="chip" class:warn={k.status !== 'active'}>{k.status}</span>{#if k.status_reason && k.status !== 'active'}<br /><span class="muted">{k.status_reason}</span>{/if}</td>
							{#if can}
								<td>
									{#if k.status !== 'cancelled'}
										<div class="row">
									<button type="button" class="btn small ghost" onclick={() => (card = { k, to: k.status === 'active' ? 'frozen' : 'active' })}>{k.status === 'active' ? 'Freeze' : 'Unfreeze'}</button>
									<button type="button" class="btn small ghost" onclick={() => (card = { k, to: 'cancelled' })}>Cancel</button>
								</div>
									{/if}
								</td>
							{/if}
						</tr>
					{/each}
				</tbody>
			</table>
		</div>
	{/if}
	{#if data.services.requests.length || data.services.flags.length}
		<h2>Requests and reports</h2>
		<ul class="history">
			{#each data.services.requests as r}
				<li>{day(r.created_at, t.theme.locale)}: {requestLabel(r)} · <span class="chip" class:warn={r.status === 'declined'}>{r.status}</span>{#if r.note}{' '}<span class="muted">“{r.note}”</span>{/if}{#if r.decision_note}{' → '}{r.decision_note}{/if}</li>
			{/each}
			{#each data.services.flags as f}
				<li>{day(f.created_at, t.theme.locale)}: reported <a class="mono" href="../transactions?q={f.ref}">{f.ref}</a> · <span class="chip" class:warn={f.status === 'open'}>{f.status}</span> <span class="muted">“{f.reason}”</span>{#if f.resolution}{' → '}{f.resolution}{/if}</li>
			{/each}
		</ul>
		{#if data.services.requests.some((r) => r.status === 'pending') || data.services.flags.some((f) => f.status === 'open')}
			<p><a href="../requests">Decide on the Requests page →</a></p>
		{/if}
	{/if}

	<h2>Transactions</h2>
	{#if data.transfers.length === 0}
		<p class="muted">None yet.</p>
	{:else}
		<div class="scroll">
			<table>
				<thead><tr><th>Date</th><th>Account</th><th>Other side</th><th>Note</th><th>Ref</th><th class="n">Amount</th></tr></thead>
				<tbody>
					{#each data.transfers as h}
						<tr>
							<td>{when(h.created_at, t.theme.locale)}</td>
							<td class="mono">{h.account}</td>
							<td>{h.other_name}<br /><span class="mono muted">{h.other_number}</span></td>
							<td>{h.note ?? ''}{#if h.reversed}{' '}<span class="chip warn">reversed</span>{/if}</td>
							<td class="mono"><a href="../transactions?q={h.ref}">{h.ref}</a></td>
							<td class="n" class:in={h.direction === 'in'}>{h.direction === 'in' ? '+' : '−'}{money(t.theme, h.amount, dec)}</td>
						</tr>
					{/each}
				</tbody>
			</table>
		</div>
	{/if}
{/if}

{#if data.actions.length}
	<h2>Central bank actions on this customer</h2>
	<ul>
		{#each data.actions as x}<li>{when(x.created_at, t.theme.locale)}: {x.action.replace(/_/g, ' ')}{x.reason ? ` · ${x.reason}` : ''}</li>{/each}
	</ul>
{/if}

{#if decide}
	<FormModal open onclose={() => (decide = '')} title={decide === 'yes' ? `Approve ${c.full_name}?` : `Decline ${c.full_name}?`} action="?/decide" submit={decide === 'yes' ? 'Approve' : 'Decline'} danger={decide === 'no'}>
		{#if decide === 'yes'}<p>This opens a checking account for them.</p>{/if}
		<input type="hidden" name="id" value={c.id} />
		<input type="hidden" name="approve" value={decide} />
		<label>Note <input name="note" maxlength="500" required={decide === 'no'} /><span class="hint">The applicant sees it.{decide === 'yes' ? ' Optional.' : ''}</span></label>
	</FormModal>
{/if}

<FormModal bind:open={opening} title="Open an account" action="?/openAccount" submit="Open account" busyLabel="Opening…">
	<input type="hidden" name="id" value={c.id} />
	<label>Type of account <select name="kind"><option value="savings">Savings</option><option value="checking">Checking</option></select></label>
</FormModal>

<FormModal bind:open={issuing} title="Issue a card" action="?/cardIssue" submit="Issue card" busyLabel="Issuing…">
	<label>
		Paid from
		<select name="account">
			{#each openAccounts as a}<option value={a.number}>{ACCOUNT_KIND[a.kind]} {a.number}</option>{/each}
		</select>
	</label>
</FormModal>

{#if status}
	{@const what = { active: ['Make this customer active?', 'Make active', 'They can send money again.'], frozen: ['Freeze this customer?', 'Freeze customer', "They can sign in but can't send money."], closed: ['Close this customer?', 'Close customer', 'All their accounts must be closed first.'] }[status]}
	<FormModal open onclose={() => (status = '')} title={what[0]} action="?/customerStatus" submit={what[1]} danger={status !== 'active'}>
		<p>{what[2]}</p>
		<input type="hidden" name="id" value={c.id} />
		<input type="hidden" name="status" value={status} />
		<label>Reason <input name="reason" required minlength="5" /></label>
	</FormModal>
{/if}

{#if account}
	{@const what = { open: ['Reopen this account?', account.a.status === 'closed' ? 'Restore account' : 'Unfreeze account', 'It works again right away.'], frozen: ['Freeze this account?', 'Freeze account', 'No money can leave it until it is unfrozen.'], closed: ['Close this account?', 'Close account', 'Its balance must be 0.'] }[account.to]}
	<FormModal open onclose={() => (account = null)} title={what[0]} action="?/accountStatus" submit={what[1]} danger={account.to !== 'open'}>
		<p><span class="mono">{account.a.number}</span>. {what[2]}</p>
		<input type="hidden" name="account" value={account.a.id} />
		<input type="hidden" name="status" value={account.to} />
		<label>Reason <input name="reason" required minlength="5" /></label>
	</FormModal>
{/if}

{#if card}
	{@const what = { frozen: ['Freeze this card?', 'Freeze card', 'Nobody can use it until it is unfrozen.'], active: ['Unfreeze this card?', 'Unfreeze card', 'It works again right away.'], cancelled: ['Cancel this card for good?', 'Cancel card', "This can't be undone."] }[card.to]}
	<FormModal open onclose={() => (card = null)} title={what[0]} action="?/cardStatus" submit={what[1]} danger={card.to !== 'active'}>
		<p>Card ending <b>{card.k.last4}</b>. {what[2]}</p>
		<input type="hidden" name="id" value={card.k.id} />
		<input type="hidden" name="status" value={card.to} />
		<label>Reason <input name="reason" required minlength="5" /></label>
	</FormModal>
{/if}

<style>
	.acts {
		margin-left: auto;
	}
	.top {
		margin-top: 1.6em;
	}
	.nowrap {
		white-space: nowrap;
	}
</style>
