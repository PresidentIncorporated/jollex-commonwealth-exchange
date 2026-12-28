<script lang="ts">
	import { page } from '$app/state';
	import { hasLevel, type AdminLevel } from '$lib/adminLevel';
	import { enhance } from '$app/forms';
	import FormModal from '$lib/components/FormModal.svelte';
	import { formatUnits, dateTime } from '$lib/format';

	let { data, form } = $props();
	const can = (need: AdminLevel) => hasLevel(page.data.user?.admin_level, need);
	const f = $derived(form as { ok?: string; error?: string; form?: string } | null);
	const amt = (minor: string | null, d: number, code: string) => (minor == null ? '–' : `${formatUnits(minor, d, d)} ${code}`);
	const STATUS: Record<string, [string, string]> = {
		awaiting_deposit: ['Waiting for payment', 'plain'],
		paying: ['Paying out', 'warn'],
		paid: ['Paid', 'good'],
		refunding: ['Sending back', 'warn'],
		refunded: ['Sent back', 'plain'],
		expired: ['Ran out', 'plain'],
		failed: ['Needs attention', 'bad']
	};
	let retry = $state<(typeof data.payouts)[number] | null>(null);
	let giveBack = $state<(typeof data.held)[number] | null>(null);
	let busy = $state('');
	const go = (name: string) => () => {
		busy = name;
		return async ({ update }: { update: () => Promise<void> }) => {
			await update();
			busy = '';
		};
	};
</script>

<svelte:head><title>Swaps · Exchange admin · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<div class="head">
			<div>
				<h1>Swaps</h1>
				<p class="lede">People pay into JEX's account at one bank; JEX swaps through the two jars and pays them at the other bank. Hosted banks settle at once. Connected banks are checked while a person's swap page is open, once a day, and when you press the button.</p>
			</div>
			<form method="POST" action="?/sweep" use:enhance={go('sweep')}>
				<button class="btn" disabled={!can('manager') || busy === 'sweep'}>{busy === 'sweep' ? 'Checking…' : 'Check banks and send payouts now'}</button>
			</form>
		</div>
		{#if f?.form === 'sweep' && f.ok}<p class="ok">{f.ok}</p>{/if}
		{#if f?.form === 'sweep' && f.error}<p class="error">{f.error}</p>{/if}

		{#if data.payouts.length}
			<h2>Payouts not sent yet</h2>
			<div class="scroll tbl">
				<table>
					<thead><tr><th>Swap</th><th>What</th><th class="r">Amount</th><th>To account</th><th>State</th><th></th></tr></thead>
					<tbody>
						{#each data.payouts as p}
							<tr>
								<td>{#if p.reference}<a href="/swap/{p.reference}">{p.reference}</a>{:else}–{/if}</td>
								<td>{p.purpose === 'swap' ? 'Payout' : 'Refund'}</td>
								<td class="r num">{amt(p.amount, p.decimals, p.currency)}</td>
								<td><code>{p.to_account}</code></td>
								<td>
									{#if p.status === 'failed'}<span class="pill bad">Refused</span>{:else}<span class="pill warn">Waiting · {p.attempts} tries</span>{/if}
									{#if p.last_error}<br /><span class="note">{p.last_error}</span>{/if}
								</td>
								<td>
									{#if p.status === 'failed'}
										<button type="button" class="btn ghost sm" disabled={!can('manager')} onclick={() => (retry = p)}>Try again</button>
									{/if}
								</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		{/if}

		{#if data.held.length}
			<h2>Money held for the team</h2>
			<p class="note">JEX couldn't tell which account these came from, so it can't send them back by itself. Find the sender and return the money.</p>
			<div class="scroll tbl">
				<table>
					<thead><tr><th>Received</th><th class="r">Amount</th><th>Payment note</th><th></th></tr></thead>
					<tbody>
						{#each data.held as d}
							<tr>
								<td>{dateTime(d.received_at)}</td>
								<td class="r num">{amt(d.amount, d.decimals, d.currency)}</td>
								<td>{d.reference ?? '–'}{#if d.note}<br /><span class="note">{d.note}</span>{/if}</td>
								<td>
									<button type="button" class="btn ghost sm" disabled={!can('director')} onclick={() => (giveBack = d)}>Return</button>
								</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		{/if}

		<h2>Latest swaps</h2>
		{#if data.swaps.length === 0}
			<div class="empty"><b>No swaps yet</b>They show up here once someone starts one on Swap.</div>
		{:else}
			<div class="scroll tbl">
				<table>
					<thead><tr><th>Reference</th><th>Who</th><th class="r">Paid</th><th class="r">Got</th><th>State</th><th>Started</th></tr></thead>
					<tbody>
						{#each data.swaps as w}
							<tr>
								<td><a href="/swap/{w.reference}">{w.reference}</a></td>
								<td>{w.who ?? '–'}</td>
								<td class="r num">{amt(w.amount_in, w.from.decimals, w.from.code)}</td>
								<td class="r num">{w.amount_out ? amt(w.amount_out, w.to.decimals, w.to.code) : `quote ${amt(w.quoted_out, w.to.decimals, w.to.code)}`}</td>
								<td><span class="pill {STATUS[w.status][1]}">{STATUS[w.status][0]}</span>{#if w.status_note}<br /><span class="note">{w.status_note}</span>{/if}</td>
								<td>{dateTime(w.created_at)}</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		{/if}
	</div>
</section>

<FormModal open={!!retry} onclose={() => (retry = null)} title="Try this payout again" action="?/retry" submit="Try again" busyLabel="Sending…" disabled={!can('manager')}>
	{#if retry}
		<p>{amt(retry.amount, retry.decimals, retry.currency)} to <code>{retry.to_account}</code></p>
		{#if retry.last_error}<p class="note">The bank refused it: {retry.last_error}</p>{/if}
		<input type="hidden" name="id" value={retry.id} />
		{#if can('director')}<label>Pay into a different account <input name="to_account" autocomplete="off" /><span class="hint">Leave empty to use the same account.</span></label>{/if}
	{/if}
</FormModal>

<FormModal open={!!giveBack} onclose={() => (giveBack = null)} title="Return this money" action="?/returnDeposit" submit="Return money" busyLabel="Sending…" disabled={!can('director')}>
	{#if giveBack}
		<p>{amt(giveBack.amount, giveBack.decimals, giveBack.currency)}, received {dateTime(giveBack.received_at)}{giveBack.reference ? ` (${giveBack.reference})` : ''}</p>
		<input type="hidden" name="id" value={giveBack.id} />
		<label>Account to return it to <input name="to_account" required autocomplete="off" /></label>
		<label>Reason <input name="reason" required minlength="5" /></label>
	{/if}
</FormModal>

<style>
	.head {
		display: flex;
		justify-content: space-between;
		align-items: flex-start;
		gap: 24px;
		flex-wrap: wrap;
	}
	.head .lede {
		max-width: 680px;
	}
	.r {
		text-align: right;
	}
	code {
		font-size: 13px;
	}
	h2 {
		margin-top: 28px;
	}
</style>
