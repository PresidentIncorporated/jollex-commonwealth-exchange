<script lang="ts">
	import { label } from '@jex/core';
	import { bankTheme } from '$lib/bank/theme';
	import { money, day, requestLabel, cardNumber } from '$lib/bank/money';
	import FormModal from '$lib/components/FormModal.svelte';
	import Flash from '$lib/bank/Flash.svelte';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const active = $derived(data.me!.customer!.status === 'active');
	const accounts = $derived(data.me!.accounts.filter((a) => a.status !== 'closed'));
	const open = $derived(accounts.filter((a) => a.status === 'open'));
	const kindLabel = (k: string) => (k === 'savings' ? label(t.theme, 'savings', 'Savings') : label(t.theme, 'checking', 'Checking'));
	const pending = $derived(data.requests.filter((r) => r.status === 'pending'));
	const past = $derived(data.requests.filter((r) => r.status !== 'pending'));
	const STATUS: Record<string, string> = { pending: 'Waiting', approved: 'Approved', declined: 'Declined', withdrawn: 'Withdrawn', open: 'Open', resolved: 'Answered' };
	let ask = $state<'' | 'card' | 'open_account' | 'close_account'>('');
	const ASK = { card: 'Ask for a debit card', open_account: 'Ask for another account', close_account: 'Ask to close an account' };
	let naming = $state(false);
	const fullName = $derived(data.me!.customer!.full_name.trim());
	const initialName = $derived(
		fullName.includes(' ') ? `${fullName.split(/\s+/)[0]} ${fullName.split(/\s+/).at(-1)![0].toUpperCase()}.` : fullName
	);
	const nameDisplay = $derived(data.me!.customer!.name_display ?? 'initial');
</script>

<svelte:head><title>Cards & requests · {t.theme.displayName}</title></svelte:head>

<h1>Cards & requests</h1>
<Flash {form} />

<h2>Your cards</h2>
{#if data.cards.length === 0}
	<p class="muted">You don't have a card yet. Ask for one below.</p>
{:else}
	<div class="cards">
		{#each data.cards as k (k.id)}
			<div class="card" class:off={k.status !== 'active'}>
				<div class="top"><b>{t.theme.displayName}</b><span>Debit</span></div>
				<div class="num mono">
					{#if form?.revealed?.id === k.id && form.revealed.number}{cardNumber(form.revealed.number)}{:else}•••• •••• •••• {k.last4}{/if}
				</div>
				<div class="bottom"><span>{k.name_on_card}</span><span class="mono">{k.expires}</span></div>
			</div>
			<div class="card-info">
				<p>
					<span class="chip" class:warn={k.status !== 'active'}>{k.status === 'active' ? 'Active' : k.status === 'frozen' ? 'Frozen' : 'Cancelled'}</span>
					Paid from <span class="mono">{k.account}</span>
				</p>
				{#if k.status_reason && k.status !== 'active'}<p class="muted">{k.status_reason}</p>{/if}
				{#if k.status !== 'cancelled'}
					<div class="row">
						{#if k.status === 'active'}
							<form method="POST" action="?/freeze"><input type="hidden" name="id" value={k.id} /><button class="btn small ghost" name="frozen" value="yes">Freeze card</button></form>
						{:else if k.frozen_by === 'customer'}
							<form method="POST" action="?/freeze"><input type="hidden" name="id" value={k.id} /><button class="btn small" name="frozen" value="no">Unfreeze</button></form>
						{:else}
							<span class="muted">Frozen by the central bank. Contact them to unfreeze it.</span>
						{/if}
						{#if form?.revealed?.id !== k.id}
							<form method="POST" action="?/reveal"><input type="hidden" name="id" value={k.id} /><button class="btn small ghost">Show number</button></form>
						{/if}
					</div>
				{/if}
			</div>
		{/each}
	</div>
{/if}

<h2>Ask the central bank</h2>
{#if !active}
	<p class="alert">Your customer record is frozen, so you can't make new requests. Contact the central bank.</p>
{:else}
	<div class="row">
		<button type="button" class="btn" disabled={!open.length} onclick={() => (ask = 'card')}>Get a debit card</button>
		<button type="button" class="btn ghost" onclick={() => (ask = 'open_account')}>Open another account</button>
		<button type="button" class="btn ghost" disabled={!accounts.length} onclick={() => (ask = 'close_account')}>Close an account</button>
	</div>
{/if}

{#if pending.length || past.length}
	<h2>Your requests</h2>
	<div class="scroll">
		<table>
			<thead><tr><th>Asked</th><th>Request</th><th>Status</th><th>Answer</th><th></th></tr></thead>
			<tbody>
				{#each [...pending, ...past] as r (r.id)}
					<tr>
						<td>{day(r.created_at, t.theme.locale)}</td>
						<td>{requestLabel(r)}{#if r.note}<br /><span class="muted">{r.note}</span>{/if}</td>
						<td><span class="chip" class:warn={r.status === 'declined'}>{STATUS[r.status]}</span></td>
						<td>
							{#if r.result?.account && r.kind === 'open_account'}Account <span class="mono">{r.result.account}</span> is open.{/if}
							{#if r.result?.card}Card ending {r.result.card} issued.{/if}
							{#if r.decision_note}<span class="muted">{r.decision_note}</span>{/if}
						</td>
						<td class="n">
							{#if r.status === 'pending'}
								<form method="POST" action="?/withdraw"><input type="hidden" name="id" value={r.id} /><button class="btn small ghost">Withdraw</button></form>
							{/if}
						</td>
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
{/if}

<h2>How others see your name</h2>
<p>People see <b>{nameDisplay === 'full' ? fullName : initialName}</b> when they pay you, get paid by you or look up your account. The central bank always sees your full name.</p>
<button type="button" class="btn small ghost" onclick={() => (naming = true)}>Change</button>

<h2>Payments you reported</h2>
{#if data.flags.length === 0}
	<p class="muted">None. If a payment looks wrong, open the account and choose "Report" next to it.</p>
{:else}
	<div class="scroll">
		<table>
			<thead><tr><th>Reported</th><th>Payment</th><th>What's wrong</th><th>Status</th><th></th></tr></thead>
			<tbody>
				{#each data.flags as f (f.id)}
					<tr>
						<td>{day(f.created_at, t.theme.locale)}</td>
						<td><span class="mono">{f.ref}</span><br /><span class="muted">{money(t.theme, f.amount, dec)}</span></td>
						<td>{f.reason}{#if f.resolution}<br /><b>Answer:</b> {f.resolution}{/if}</td>
						<td><span class="chip">{STATUS[f.status] ?? f.status}</span></td>
						<td class="n">
							{#if f.status === 'open'}
								<form method="POST" action="?/unflag"><input type="hidden" name="id" value={f.id} /><button class="btn small ghost">Withdraw</button></form>
							{/if}
						</td>
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
{/if}

{#if ask}
	<FormModal open onclose={() => (ask = '')} title={ASK[ask]} action="?/request" submit="Send request" busyLabel="Sending…">
		<input type="hidden" name="kind" value={ask} />
		{#if ask === 'open_account'}
			<label>
				Type of account
				<select name="account_kind">
					<option value="savings">{kindLabel('savings')}</option>
					<option value="checking">{kindLabel('checking')}</option>
				</select>
			</label>
		{:else}
			<label>
				{ask === 'card' ? 'Card paid from' : 'Account to close'}
				<select name="account" required>
					{#each ask === 'card' ? open : accounts as a}
						<option value={a.id}>{kindLabel(a.kind)} {a.number} · {money(t.theme, a.balance, dec)}</option>
					{/each}
				</select>
				{#if ask === 'close_account'}<span class="hint">The account must be empty. Send the money to another account first.</span>{/if}
			</label>
		{/if}
		<label>Note for the central bank <input name="note" maxlength="300" /><span class="hint">Optional</span></label>
	</FormModal>
{/if}

<FormModal bind:open={naming} title="How others see your name" action="?/nameDisplay" submit="Save">
	<label class="check"><input type="radio" name="name_display" value="initial" checked={nameDisplay === 'initial'} /> {initialName} (first name and last initial)</label>
	<label class="check"><input type="radio" name="name_display" value="full" checked={nameDisplay === 'full'} /> {fullName} (full name)</label>
</FormModal>

<style>
	.cards {
		display: grid;
		grid-template-columns: minmax(0, 320px) 1fr;
		gap: 14px 20px;
		align-items: center;
	}
	.card {
		aspect-ratio: 1.586;
		border-radius: 14px;
		padding: 16px 18px;
		display: flex;
		flex-direction: column;
		justify-content: space-between;
		background: linear-gradient(135deg, var(--n-primary), color-mix(in srgb, var(--n-primary) 55%, #000));
		color: var(--n-on-primary);
		box-shadow: 0 6px 18px rgb(0 0 0 / 0.18);
	}
	.card.off {
		filter: grayscale(1);
		opacity: 0.6;
	}
	.card .top,
	.card .bottom {
		display: flex;
		justify-content: space-between;
		gap: 8px;
		font-size: 13px;
	}
	.card .num {
		font-size: 19px;
		letter-spacing: 0.06em;
	}
	.card-info p {
		margin: 0 0 8px;
	}
	@media (max-width: 620px) {
		.cards {
			grid-template-columns: 1fr;
		}
	}
</style>
