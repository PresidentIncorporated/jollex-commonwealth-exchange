<script lang="ts">
	import { invalidateAll } from '$app/navigation';
	import { formatUnits, dateTime as date } from '$lib/format';

	let { data } = $props();
	const s = $derived(data.swap);
	const money = (minor: string | null, d: number, code: string) => (minor == null ? '–' : `${formatUnits(minor, d, d)} ${code}`);
	const pay = $derived(money(s.amount_in, s.from.decimals, s.from.code));
	const live = $derived(['awaiting_deposit', 'paying', 'refunding'].includes(s.status));
	// One-click payment: hosted banks have a pay page for the swap; connected banks may offer one
	// (pay_url from their connection test), opened with JEX's account, the amount and the reference.
	const payLink = $derived.by(() => {
		const d = s.deposit;
		if (d.membership === 'hosted' && d.bank_url) return `${d.bank_url}/pay/${s.reference}`;
		if (d.membership === 'connected' && d.pay_url && d.account_number) {
			const q = new URLSearchParams({ to: d.account_number, amount: formatUnits(s.amount_in, s.from.decimals, s.from.decimals).replace(/,/g, ''), reference: s.reference });
			return `${d.pay_url}?${q}`;
		}
		return null;
	});

	// Keep the page up to date while something is still happening.
	let now = $state(Date.now());
	$effect(() => {
		if (!live) return;
		const tick = setInterval(() => (now = Date.now()), 1000);
		const poll = setInterval(() => {
			if (document.visibilityState === 'visible') invalidateAll();
		}, 8000);
		return () => {
			clearInterval(tick);
			clearInterval(poll);
		};
	});
	const left = $derived(Math.max(0, Date.parse(s.expires_at) - now));
	const mmss = (ms: number) => `${Math.floor(ms / 60000)}:${String(Math.floor((ms % 60000) / 1000)).padStart(2, '0')}`;

	let copied = $state('');
	async function copy(text: string, what: string) {
		try {
			await navigator.clipboard.writeText(text);
			copied = what;
			setTimeout(() => (copied = ''), 1500);
		} catch {
			/* the text is on screen to copy by hand */
		}
	}
	const STATUS: Record<string, { label: string; kind: string }> = {
		awaiting_deposit: { label: 'Waiting for your payment', kind: 'warn' },
		paying: { label: 'Paying you', kind: 'warn' },
		paid: { label: 'Done', kind: 'good' },
		refunding: { label: 'Sending your money back', kind: 'warn' },
		refunded: { label: 'Money sent back', kind: 'plain' },
		expired: { label: 'Ran out', kind: 'plain' },
		failed: { label: 'Needs the JEX team', kind: 'bad' }
	};
</script>

<svelte:head><title>Swap {s.reference} · JEX</title></svelte:head>

<section class="band">
	<div class="wrap narrow">
		<p class="crumb"><a href="/swap">Swap</a> / {s.reference}</p>
		<h1>{pay} → {s.to.code} <span class="pill {STATUS[s.status].kind}">{STATUS[s.status].label}</span></h1>

		{#if s.status === 'awaiting_deposit'}
			<div class="card steps">
				<h2>Pay to finish your swap</h2>
				{#if payLink}
					<div class="oneclick">
						<a class="btn" href={payLink} target="_blank" rel="noopener">Pay with {s.deposit.bank_name} ↗</a>
						<p class="note">Opens your bank in a new tab with everything filled in. Sign in if asked, pick an account and approve; this page moves on by itself.</p>
					</div>
					<p class="lede">Or pay by hand: send exactly <b>{pay}</b> from your own account to JEX's account at {s.deposit.bank_name}, with the reference in the payment note.</p>
				{:else}
					<p class="lede">Send exactly <b>{pay}</b> from your own account to JEX's account at {s.deposit.bank_name}. Put the reference in the payment note so JEX knows it's yours.</p>
				{/if}
				<dl>
					<dt>Bank</dt>
					<dd>{s.deposit.bank_name}{#if s.deposit.bank_url}{' '}· <a href={s.deposit.bank_url} target="_blank" rel="noopener">open the bank</a>{/if}</dd>
					<dt>JEX's account</dt>
					<dd><code>{s.deposit.account_number}</code> <button class="link" onclick={() => copy(s.deposit.account_number ?? '', 'acct')}>{copied === 'acct' ? 'Copied' : 'Copy'}</button></dd>
					<dt>Amount</dt>
					<dd><b>{pay}</b> exactly</dd>
					<dt>Note / reference</dt>
					<dd><code class="ref">{s.reference}</code> <button class="link" onclick={() => copy(s.reference, 'ref')}>{copied === 'ref' ? 'Copied' : 'Copy'}</button></dd>
					<dt>Pay within</dt>
					<dd class="num">{left > 0 ? mmss(left) : 'time is up'}</dd>
				</dl>
				<p class="note">This page checks for your payment by itself. A different amount, a late payment or a big price move means your money is sent back.</p>
			</div>
		{:else if s.status === 'paying'}
			<p class="ok">Your payment arrived and the swap is done. JEX is paying {money(s.amount_out, s.to.decimals, s.to.code)} into {s.payout_account}.</p>
		{:else if s.status === 'paid'}
			<p class="ok">Done. {money(s.amount_out, s.to.decimals, s.to.code)} was paid into {s.payout_account}.</p>
		{:else if s.status === 'refunding'}
			<p class="error">{s.status_note ?? 'The swap couldn\'t go ahead.'} Your money is on its way back to the account it came from.</p>
		{:else if s.status === 'refunded'}
			<p class="error">{s.status_note ?? 'The swap couldn\'t go ahead.'} Your money was sent back to the account it came from.</p>
		{:else if s.status === 'expired'}
			<p class="error">This quote ran out before any money arrived. If you pay now, the money is sent back. Start a new swap instead.</p>
		{:else if s.status === 'failed'}
			<p class="error">{s.status_note}</p>
		{/if}

		<div class="card">
			<h2>Details</h2>
			<dl>
				<dt>You pay</dt><dd>{pay}</dd>
				{#if s.amount_out}
					<dt>You get</dt><dd><b>{money(s.amount_out, s.to.decimals, s.to.code)}</b></dd>
				{:else}
					<dt>You get (quote)</dt><dd>{money(s.quoted_out, s.to.decimals, s.to.code)}</dd>
					<dt>At least</dt><dd>{money(s.min_out, s.to.decimals, s.to.code)} <span class="note">or your money back</span></dd>
				{/if}
				<dt>Paid into</dt><dd><code>{s.payout_account}</code> at {s.to.nation}'s bank</dd>
				<dt>Started</dt><dd>{date(s.created_at)}</dd>
			</dl>
		</div>

		{#if s.deposits.length || s.payouts.length}
			<div class="card">
				<h2>What happened</h2>
				<ul class="log">
					{#each s.deposits as d}
						<li><b>Payment received:</b> {money(d.amount, s.from.decimals, s.from.code)}{d.from_account ? ` from ${d.from_account}` : ''} · {date(d.received_at)}{#if d.note}<br /><span class="note">{d.note}</span>{/if}</li>
					{/each}
					{#each s.payouts as p}
						{@const dec = p.currency === s.to.code ? s.to.decimals : s.from.decimals}
						<li><b>{p.purpose === 'swap' ? 'Payout' : 'Refund'}:</b> {money(p.amount, dec, p.currency)} to {p.to_account} ·
							{p.status === 'sent' ? `sent ${p.sent_at ? date(p.sent_at) : ''}` : p.status === 'pending' ? 'on its way' : 'refused by the bank'}</li>
					{/each}
				</ul>
			</div>
		{/if}
	</div>
</section>

<style>
	.narrow {
		max-width: 720px;
	}
	.crumb {
		font-size: 14px;
		color: var(--ink2);
		margin: 0 0 6px;
	}
	h1 {
		display: flex;
		align-items: center;
		gap: 12px;
		flex-wrap: wrap;
	}
	.card {
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
		padding: 18px 20px;
		margin: 16px 0;
	}
	.card h2 {
		margin: 0 0 8px;
		font-size: 18px;
	}
	.steps {
		border-color: var(--warn);
	}
	dl {
		display: grid;
		grid-template-columns: 160px 1fr;
		gap: 8px 16px;
		margin: 12px 0;
	}
	dt {
		color: var(--ink2);
	}
	dd {
		margin: 0;
	}
	code {
		font-size: 15px;
		background: var(--bg);
		border: 1px solid var(--line);
		border-radius: 6px;
		padding: 2px 6px;
	}
	.ref {
		font-weight: 700;
		letter-spacing: 0.04em;
	}
	.link {
		background: none;
		border: 0;
		color: var(--accent, #1d4ed8);
		cursor: pointer;
		font: inherit;
		padding: 0 4px;
	}
	.oneclick {
		margin: 12px 0 16px;
		display: grid;
		gap: 6px;
		justify-items: start;
	}
	.oneclick .note {
		margin: 0;
	}
	.log {
		margin: 0;
		padding-left: 18px;
		display: grid;
		gap: 8px;
	}
	@media (max-width: 600px) {
		dl {
			grid-template-columns: 1fr;
			gap: 2px;
		}
		dd {
			margin-bottom: 8px;
		}
	}
</style>
