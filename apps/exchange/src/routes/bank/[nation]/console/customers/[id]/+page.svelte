<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money, when, day, ACCOUNT_KIND, requestLabel } from '$lib/bank/money';
	import Flash from '$lib/bank/Flash.svelte';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const c = $derived(data.customer);
	const can = $derived(data.overview.role !== 'viewer');
</script>

<svelte:head><title>{c.full_name} · Console</title></svelte:head>

<p><a href="../customers">← Customers</a></p>
<div class="spread">
	<h1>{c.full_name}</h1>
	<span class="chip" class:warn={c.status !== 'active'}>{c.status}</span>
</div>
<Flash {form} />
<div class="panel">
	<p><b>Email:</b> {c.email ?? '–'} · <b>ID:</b> {c.national_id ?? '–'} · <b>Applied:</b> {when(c.created_at, t.theme.locale)}</p>
	{#if c.status_note}<p class="muted">Note: {c.status_note}</p>{/if}
</div>

{#if can && c.status === 'pending'}
	<div class="panel plain">
		<h2>Decide application</h2>
		<p class="muted">Check the name and ID against your country's records. Approving opens a checking account.</p>
		<form method="POST" action="?/decide">
			<input type="hidden" name="id" value={c.id} />
			<label for="note">Note (required to decline; the applicant sees it)</label>
			<input id="note" name="note" maxlength="500" />
			<p class="row" style="margin-top:12px">
				<button class="btn" name="approve" value="yes">Approve</button>
				<button class="btn danger" name="approve" value="no">Decline</button>
			</p>
		</form>
	</div>
{/if}

{#if c.status !== 'pending' && c.status !== 'rejected'}
	<h2>Accounts</h2>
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
								<form method="POST" action="?/accountStatus" class="row">
									<input type="hidden" name="account" value={a.id} />
									<select name="status" aria-label="New status" style="width:auto">
										{#if a.status !== 'open'}<option value="open">{a.status === 'closed' ? 'Restore' : 'Unfreeze'}</option>{/if}
										{#if a.status === 'open'}<option value="frozen">Freeze</option>{/if}
										{#if a.status !== 'closed'}<option value="closed">Close (balance must be 0)</option>{/if}
									</select>
									<input name="reason" placeholder="Reason" required minlength="5" style="width:auto;flex:1" />
									<button class="btn small">Apply</button>
								</form>
							</td>
						{/if}
					</tr>
				{/each}
			</tbody>
		</table>
	</div>

	{#if can}
		<div class="grid forms">
			{#if c.status === 'active'}
				<form method="POST" action="?/openAccount" class="panel plain">
					<h3>Open another account</h3>
					<input type="hidden" name="id" value={c.id} />
					<select name="kind" aria-label="Account type"><option value="savings">Savings</option><option value="checking">Checking</option></select>
					<p style="margin-top:10px"><button class="btn">Open account</button></p>
				</form>
			{/if}
			<form method="POST" action="?/customerStatus" class="panel plain">
				<h3>Customer status</h3>
				<input type="hidden" name="id" value={c.id} />
				<select name="status" aria-label="New customer status">
					{#if c.status !== 'active'}<option value="active">Make active</option>{/if}
					{#if c.status === 'active'}<option value="frozen">Freeze (can't send money)</option>{/if}
					{#if c.status !== 'closed'}<option value="closed">Close (all accounts closed first)</option>{/if}
				</select>
				<input name="reason" placeholder="Reason" required minlength="5" style="margin-top:8px" />
				<p style="margin-top:10px"><button class="btn ghost">Save status</button></p>
			</form>
		</div>
	{/if}

	<h2>Cards</h2>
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
										<form method="POST" action="?/cardStatus" class="row">
											<input type="hidden" name="id" value={k.id} />
											<select name="status" aria-label="New card status" style="width:auto">
												{#if k.status === 'active'}<option value="frozen">Freeze</option>{:else}<option value="active">Unfreeze</option>{/if}
												<option value="cancelled">Cancel for good</option>
											</select>
											<input name="reason" required minlength="5" placeholder="Reason" style="flex:1;min-width:120px" aria-label="Reason" />
											<button class="btn small">Apply</button>
										</form>
									{/if}
								</td>
							{/if}
						</tr>
					{/each}
				</tbody>
			</table>
		</div>
	{/if}
	{#if can && c.status === 'active'}
		<form method="POST" action="?/cardIssue" class="row" style="margin-top:12px">
			<select name="account" aria-label="Account for the new card" style="width:auto">
				{#each data.accounts.filter((a) => a.status === 'open') as a}<option value={a.number}>{ACCOUNT_KIND[a.kind]} {a.number}</option>{/each}
			</select>
			<button class="btn ghost">Issue a card</button>
		</form>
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

<style>
	.forms {
		grid-template-columns: repeat(auto-fill, minmax(300px, 1fr));
		margin-top: var(--gap);
	}
	.forms .panel {
		margin: 0;
	}
	.nowrap {
		white-space: nowrap;
	}
</style>
