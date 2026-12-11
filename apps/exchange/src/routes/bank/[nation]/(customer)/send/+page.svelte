<script lang="ts">
	import { label } from '@jex/core';
	import { bankTheme } from '$lib/bank/theme';
	import { money } from '$lib/bank/money';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const accounts = $derived(data.me!.accounts.filter((a) => a.status === 'open'));
	const kindLabel = (k: string) => (k === 'savings' ? label(t.theme, 'savings', 'Savings') : label(t.theme, 'checking', 'Checking'));
	const fromAcct = $derived(accounts.find((a) => a.id === form?.from));
	const toMinor = (s: string) => {
		const [w, f = ''] = s.split('.');
		return BigInt(w + f.padEnd(dec, '0').slice(0, dec));
	};
</script>

<svelte:head><title>Send money · {t.theme.displayName}</title></svelte:head>

<h1>Send money</h1>

{#if form?.sent}
	<div class="alert ok" role="status">
		Sent {money(t.theme, form.sent.amount, dec)} to {form.sent.to_name}. Reference <span class="mono">{form.sent.ref}</span>.
	</div>
	<p><a class="btn" href={data.base}>Back to overview</a> <a class="btn ghost" href="{data.base}/send">Send another</a></p>
{:else if form?.confirm}
	<!-- JEX safety screen: same look in every country, not themable. -->
	<div class="safety" aria-label="Confirm payment">
		<h2>Confirm payment <small>JEX safety screen</small></h2>
		<dl>
			<dt>To</dt><dd>{form.toName}<br /><span class="mono">{form.to}</span></dd>
			<dt>Amount</dt><dd>{money(t.theme, toMinor(form.amount), dec)}</dd>
			<dt>From</dt><dd>{fromAcct ? kindLabel(fromAcct.kind) + ' ' + fromAcct.number : ''}</dd>
			{#if form.note}<dt>Note</dt><dd>{form.note}</dd>{/if}
		</dl>
		<p style="font-size:14px">Check the name. Payments to the wrong person can only be undone by the central bank.</p>
		<form method="POST" action="?/send" class="row">
			<input type="hidden" name="from" value={form.from} />
			<input type="hidden" name="to" value={form.to} />
			<input type="hidden" name="amount" value={form.amount} />
			<input type="hidden" name="note" value={form.note} />
			<button class="btn">Send now</button>
			<a class="btn ghost" href="{data.base}/send">Cancel</a>
		</form>
	</div>
{:else}
	{#if form?.error}<p class="alert" role="alert">{form.error}</p>{/if}
	{#if data.me!.customer!.status !== 'active' || accounts.length === 0}
		<p class="alert">You can't send money right now.</p>
	{:else}
		<form method="POST" action="?/review" class="panel" style="max-width:520px">
			<label for="from">From</label>
			<select id="from" name="from">
				{#each accounts as a}
					<option value={a.id} selected={form?.from === a.id}>{kindLabel(a.kind)} · {money(t.theme, a.balance, dec)}</option>
				{/each}
			</select>
			<label for="to">To account number</label>
			<input id="to" name="to" required placeholder="{data.site.nation.code}-CB-0000000000-00" value={form?.to ?? ''} class="mono" autocomplete="off" />
			<label for="amount">Amount ({data.site.currency!.code})</label>
			<input id="amount" name="amount" required inputmode="decimal" pattern={'[0-9,]+([.][0-9]{1,' + dec + '})?'} value={form?.amount ?? ''} />
			<label for="note">Note (optional)</label>
			<input id="note" name="note" maxlength="200" value={form?.note ?? ''} />
			<p style="margin-top:16px"><button class="btn">Review</button></p>
		</form>
	{/if}
{/if}
