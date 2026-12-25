<script lang="ts">
	import { page } from '$app/state';
	import { hasLevel, type AdminLevel } from '$lib/adminLevel';
	import { enhance } from '$app/forms';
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
			{#if f?.form === 'retry' && f.ok}<p class="ok">{f.ok}</p>{/if}
			{#if f?.form === 'retry' && f.error}<p class="error">{f.error}</p>{/if}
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
										<form method="POST" action="?/retry" class="row" use:enhance={go('retry' + p.id)}>
											<input type="hidden" name="id" value={p.id} />
											<input name="to_account" placeholder="Same account" aria-label="Pay into a different account (optional)" />
											<button class="btn ghost" disabled={!can('manager') || busy === 'retry' + p.id}>Try again</button>
										</form>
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
			{#if f?.form === 'return' && f.ok}<p class="ok">{f.ok}</p>{/if}
			{#if f?.form === 'return' && f.error}<p class="error">{f.error}</p>{/if}
			<div class="scroll tbl">
				<table>
					<thead><tr><th>Received</th><th class="r">Amount</th><th>Payment note</th><th>Return it</th></tr></thead>
					<tbody>
						{#each data.held as d}
							<tr>
								<td>{dateTime(d.received_at)}</td>
								<td class="r num">{amt(d.amount, d.decimals, d.currency)}</td>
								<td>{d.reference ?? '–'}{#if d.note}<br /><span class="note">{d.note}</span>{/if}</td>
								<td>
									<form method="POST" action="?/returnDeposit" class="row" use:enhance={go('ret' + d.id)}>
										<input type="hidden" name="id" value={d.id} />
										<input name="to_account" placeholder="Account number" required aria-label="Account to return it to" />
										<input name="reason" placeholder="Why" required minlength="5" aria-label="Reason" />
										<button class="btn ghost" disabled={!can('director') || busy === 'ret' + d.id}>Return</button>
									</form>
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
	.row {
		display: flex;
		gap: 6px;
		flex-wrap: wrap;
	}
	.row input {
		min-width: 0;
		width: 150px;
		padding: 6px 8px;
		border: 1px solid var(--line);
		border-radius: 6px;
		background: var(--bg);
		color: var(--ink);
	}
	code {
		font-size: 13px;
	}
	h2 {
		margin-top: 28px;
	}
</style>
