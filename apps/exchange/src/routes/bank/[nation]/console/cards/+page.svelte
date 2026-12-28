<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { day } from '$lib/bank/money';
	import FormModal from '$lib/components/FormModal.svelte';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const can = $derived(data.overview.role !== 'viewer');
	const c = $derived(`${data.base}/console`);
	let issuing = $state(false);
	let card = $state<{ k: (typeof data.cards)[number]; to: 'frozen' | 'active' | 'cancelled' } | null>(null);
	const live = $derived(data.cards.filter((k) => k.status !== 'cancelled').length);
</script>

<svelte:head><title>Cards · Console</title></svelte:head>

<div class="spread">
	<h1>Debit cards</h1>
	{#if can}<button type="button" class="btn" onclick={() => (issuing = true)}>Issue a card</button>{/if}
</div>
<div class="spread">
	<form method="GET" class="row">
		<input type="search" name="q" value={data.q ?? ''} placeholder="Name, account or last 4 digits" aria-label="Search cards" style="width:280px" />
		<button class="btn ghost small">Search</button>
	</form>
</div>

<p class="muted">{data.q ? `${data.cards.length} found` : `${live} in use, ${data.cards.length - live} cancelled`}.</p>
{#if data.cards.length === 0}
	<p class="muted">No cards{data.q ? ' match that search' : ' yet'}.</p>
{:else}
	<div class="scroll">
		<table>
			<thead><tr><th>Card</th><th>Customer</th><th>Account</th><th>Issued</th><th>Status</th>{#if can}<th>Change</th>{/if}</tr></thead>
			<tbody>
				{#each data.cards as k (k.id)}
					<tr>
						<td class="mono">•••• {k.last4}<br /><span class="muted">exp {k.expires}</span></td>
						<td><a href="{c}/customers/{k.customer_id}">{k.customer}</a></td>
						<td class="mono">{k.account}</td>
						<td>{day(k.created_at, t.theme.locale)}</td>
						<td>
							<span class="chip" class:warn={k.status !== 'active'}>{k.status}</span>
							{#if k.status === 'frozen'}<br /><span class="muted">by {k.frozen_by === 'bank' ? 'the bank' : 'the customer'}</span>{/if}
							{#if k.status_reason && k.status !== 'active'}<br /><span class="muted">{k.status_reason}</span>{/if}
						</td>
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

<FormModal bind:open={issuing} title="Issue a card" action="?/cardIssue" submit="Issue card" busyLabel="Issuing…">
	<p class="muted">Customers usually ask from their Cards & requests page. You can also issue one directly for any open customer account (at most 3 per account).</p>
	<label>Account number <input name="account" required placeholder="{data.site.nation.code}-CB-0000000000-00" class="mono" autocomplete="off" /></label>
</FormModal>
{#if card}
	{@const what = { frozen: ['Freeze this card?', 'Freeze card', 'Nobody can use it until it is unfrozen.'], active: ['Unfreeze this card?', 'Unfreeze card', 'It works again right away.'], cancelled: ['Cancel this card for good?', 'Cancel card', "This can't be undone."] }[card.to]}
	<FormModal open onclose={() => (card = null)} title={what[0]} action="?/cardStatus" submit={what[1]} danger={card.to !== 'active'}>
		<p>Card ending <b>{card.k.last4}</b>. {what[2]}</p>
		<input type="hidden" name="id" value={card.k.id} />
		<input type="hidden" name="status" value={card.to} />
		<label>Reason <input name="reason" required minlength="5" /></label>
	</FormModal>
{/if}
