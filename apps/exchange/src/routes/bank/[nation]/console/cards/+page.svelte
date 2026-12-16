<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { day } from '$lib/bank/money';
	import Flash from '$lib/bank/Flash.svelte';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const can = $derived(data.overview.role !== 'viewer');
	const c = $derived(`${data.base}/console`);
	const live = $derived(data.cards.filter((k) => k.status !== 'cancelled').length);
</script>

<svelte:head><title>Cards · Console</title></svelte:head>

<div class="spread">
	<h1>Debit cards</h1>
	<form method="GET" class="row">
		<input type="search" name="q" value={data.q ?? ''} placeholder="Name, account number or last 4 digits" aria-label="Search cards" style="width:280px" />
		<button class="btn ghost small">Search</button>
	</form>
</div>
<Flash {form} />

{#if can}
	<details class="panel plain" style="margin-bottom:var(--gap, 16px)">
		<summary><b>Issue a card</b></summary>
		<p class="muted">Customers usually ask from their Cards & requests page. You can also issue one directly for any open customer account (at most 3 per account).</p>
		<form method="POST" action="?/cardIssue" class="row">
			<input name="account" required placeholder="{data.site.nation.code}-CB-0000000000-00" class="mono" aria-label="Account number" style="flex:1;min-width:220px" />
			<button class="btn">Issue card</button>
		</form>
	</details>
{/if}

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
									<form method="POST" action="?/cardStatus" class="row">
										<input type="hidden" name="id" value={k.id} />
										<select name="status" aria-label="New status" style="width:auto">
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
