<script lang="ts">
	import { enhance } from '$app/forms';
	import { accountName } from '$lib/bank/accounts';
	import { bankTheme } from '$lib/bank/theme';
	import { money } from '$lib/bank/money';
	import { formatUnits } from '$lib/format';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const b = $derived(data.bill);
	const accounts = $derived((data.me?.accounts ?? []).filter((a) => a.status === 'open'));
	const enough = (a: { balance: string }) => BigInt(a.balance) >= BigInt(b.amount);
	let from = $state('');
	$effect(() => {
		if (!from || !accounts.some((a) => a.id === from)) from = (accounts.find(enough) ?? accounts[0])?.id ?? '';
	});
	const chosen = $derived(accounts.find((a) => a.id === from));
	let busy = $state(false);
	// On a bank's own subdomain the swap page lives on the main JEX site, so only link it on path addresses.
	const swapHref = $derived(data.base ? `/swap/${b.reference}` : null);
	const STATUS: Record<string, string> = {
		paying: 'Your payment already arrived. JEX is paying you out.',
		paid: 'This swap is already done.',
		refunding: 'This swap was cancelled and your money is on its way back.',
		refunded: 'This swap was cancelled and your money was sent back.',
		expired: 'This quote ran out. Start a new swap on JEX.',
		failed: 'This swap needs the JEX team. Nothing more to pay.'
	};
</script>

<svelte:head><title>Pay for swap {b.reference} · {t.theme.displayName}</title></svelte:head>

<h1>Pay for your JEX swap</h1>

{#if form?.paid}
	<div class="alert ok" role="status">
		Paid {money(t.theme, form.paid.amount, dec)} to the Jollex Commonwealth Exchange. Bank reference <span class="mono">{form.paid.ref}</span>.
		{form.paid.swap_status === 'paying' || form.paid.swap_status === 'paid'
			? 'JEX has your payment and the swap went through.'
			: 'JEX has your payment; check the swap page for what happens next.'}
	</div>
	<p>You can close this tab. The swap page on JEX updates by itself.</p>
	<p>
		{#if swapHref}<a class="btn" href={swapHref}>Back to the swap</a>{/if}
		<a class="btn ghost" href={data.base || '/'}>Go to my accounts</a>
	</p>
{:else if !b.payable}
	<p class="alert">{STATUS[b.status] ?? (b.status === 'awaiting_deposit' ? 'This quote has run out. Start a new swap on JEX.' : 'This swap can\'t be paid now.')}</p>
	{#if swapHref}<p><a class="btn ghost" href={swapHref}>Open the swap on JEX</a></p>{/if}
{:else if b.customer !== 'active' || accounts.length === 0}
	<p class="alert">You need an open account at {t.theme.displayName} to pay from here. You can still pay by hand: send {money(t.theme, b.amount, dec)} to <span class="mono">{b.jex_number}</span> with <span class="mono">{b.reference}</span> as the note.</p>
{:else}
	<!-- JEX safety screen: same look in every country, not themable. -->
	<form
		method="POST"
		action="?/pay"
		class="safety"
		aria-label="Authorize payment"
		use:enhance={() => {
			busy = true;
			return async ({ update }) => {
				await update();
				busy = false;
			};
		}}
	>
		<h2>Authorize payment <small>JEX safety screen</small></h2>
		<dl>
			<dt>To</dt><dd>Jollex Commonwealth Exchange<br /><span class="mono">{b.jex_number}</span></dd>
			<dt>Amount</dt><dd><b>{money(t.theme, b.amount, dec)}</b></dd>
			<dt>Note</dt><dd><span class="mono">{b.reference}</span></dd>
			<dt>For</dt><dd>About {formatUnits(b.quoted_out, b.to_decimals, b.to_decimals)} {b.to_code}, paid out by JEX</dd>
			<dt>From</dt>
			<dd>
				<select name="from" bind:value={from} aria-label="Pay from">
					{#each accounts as a}
						<option value={a.id}>{accountName(t.theme, a, accounts)} · {money(t.theme, a.balance, dec)}</option>
					{/each}
				</select>
			</dd>
		</dl>
		{#if chosen && !enough(chosen)}<p class="alert" role="alert">That account doesn't have enough money.</p>{/if}
		{#if form?.error}<p class="alert" role="alert">{form.error}</p>{/if}
		<p style="font-size:14px">The amount, account and note come from your swap and can't be changed. If the price moves too far before JEX gets the money, it's sent back to this account.</p>
		<div class="row">
			<button class="btn" disabled={busy || !chosen || !enough(chosen)}>{busy ? 'Paying…' : 'Authorize payment'}</button>
			{#if swapHref}<a class="btn ghost" href={swapHref}>Cancel</a>{/if}
		</div>
	</form>
{/if}

<style>
	select {
		max-width: 100%;
	}
</style>
