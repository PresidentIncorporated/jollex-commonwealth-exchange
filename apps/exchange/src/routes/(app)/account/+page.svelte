<script lang="ts">
	import { page } from '$app/state';
	import { STATUS_LABEL, BANK_MODE_LABEL, day } from '$lib/site/applications';
	import { tierLabel, formatUnits, dateTime } from '$lib/format';
	import { fmtRate } from '$lib/rates';
	import Spark from '$lib/components/Spark.svelte';
	import { countrySteps } from '$lib/country';

	let { data, form } = $props();
	const open = $derived(data.me.applications.find((a) => a.status === 'submitted' || a.status === 'reviewing'));
	const watch = $derived([...data.tickers].sort((a, b) => b.change_24h - a.change_24h).slice(0, 6));
	const pct = (n: number) => `${n > 0 ? '+' : ''}${n.toFixed(2)}%`;
	const SWAP_STATUS: Record<string, string> = {
		awaiting_deposit: 'Waiting for payment', paying: 'Paying you', paid: 'Done', refunding: 'Sending back',
		refunded: 'Sent back', expired: 'Ran out', failed: 'Needs the JEX team'
	};
</script>

<svelte:head><title>Portfolio · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Portfolio</h1>
		<p class="lede">Signed in as <b>{data.me.email}</b>.</p>
		{#if form?.error}<p class="error" role="alert">{form.error}</p>{/if}
		{#if page.url.searchParams.has('sent') && !form}<p class="ok" role="status">Application sent. The Membership Committee will review it, and you'll see its status here.</p>{/if}
		{#if form?.message}<p class="ok" role="status">{form.message}</p>{/if}

		<div class="cols">
			<div class="stack">
				{#if data.countries.length}
					<div class="panel">
						<div class="ph"><h2>Your {data.countries.length === 1 ? 'country' : 'countries'}</h2></div>
						{#each data.countries as c}
							{@const steps = countrySteps(c)}
							{@const done = steps.filter((s) => s.done).length}
							<a class="country" href="/country/{c.code}">
								<span class="flag">{c.code}</span>
								<span class="cn"><b>{c.name}</b>{#if c.is_sandbox}{' '}<span class="pill warn">Test</span>{/if}<br /><span class="note">{c.currency ? `${c.currency.code} · ` : ''}{tierLabel(c.tier)} · {c.membership === 'hosted' ? 'Hosted bank' : 'Own central bank'}</span></span>
								<span class="prog" title="{done} of {steps.length} steps done">
									<span class="dots">{#each steps as s}<i class:on={s.done}></i>{/each}</span>
									<span class="note">{c.jar ? 'Listed' : steps.find((s) => !s.done)?.label}</span>
								</span>
								<span class="go">Manage →</span>
							</a>
						{/each}
					</div>
				{/if}

				<div class="panel">
					<div class="ph"><h2>Your swaps</h2><a class="btn ghost" href="/swap">New swap</a></div>
					{#if data.swaps.length === 0}
						<div class="empty"><b>No swaps yet</b>Change one member currency into another on <a href="/swap">Swap</a>.</div>
					{:else}
						{#each data.swaps.slice(0, 10) as w}
							<a class="swap" href="/swap/{w.reference}">
								<span><b>{formatUnits(w.amount_in, w.from.decimals, w.from.decimals)} {w.from.code} → {w.amount_out ? formatUnits(w.amount_out, w.to.decimals, w.to.decimals) + ' ' : ''}{w.to.code}</b><br /><span class="note">{w.reference} · {dateTime(w.created_at)}</span></span>
								<span class="pill" class:good={w.status === 'paid'} class:warn={['awaiting_deposit', 'paying', 'refunding', 'failed'].includes(w.status)}>{SWAP_STATUS[w.status]}</span>
							</a>
						{/each}
					{/if}
				</div>

				<div class="panel">
					<div class="ph">
						<h2>Membership applications</h2>
						{#if !open}<a class="btn ghost" href="/apply">New application</a>{/if}
					</div>
					{#if data.me.applications.length === 0}
						<div class="empty"><b>No applications yet</b>Want your country to join? <a href="/apply">Apply to join JEX</a>.</div>
					{:else}
						{#each data.me.applications as a}
							<div class="app">
								<div>
									<b>{a.country_name}</b> <span class="pill" class:good={a.status === 'approved'} class:warn={a.status === 'declined'}>{STATUS_LABEL[a.status]}</span>
									<p class="note">Sent {day(a.created_at)} · {a.currency_name} ({a.currency_code}) · {BANK_MODE_LABEL[a.bank_mode]}</p>
									{#if a.review_note}<p class="note"><b>Note from JEX:</b> {a.review_note}</p>{/if}
								</div>
								{#if a.status === 'submitted' || a.status === 'reviewing'}
									<form method="POST" action="?/withdraw">
										<input type="hidden" name="id" value={a.id} />
										<button class="btn ghost">Withdraw</button>
									</form>
								{/if}
							</div>
						{/each}
					{/if}
				</div>
			</div>

			<aside class="panel">
				<div class="ph"><h2>Markets</h2><a href="/exchange">All →</a></div>
				{#if watch.length === 0}
					<p class="note">No markets are open yet.</p>
				{:else}
					{#each watch as t}
						<a class="w" href="/exchange/{t.code}">
							<b>{t.code}</b>
							<Spark points={t.spark} width={70} height={22} />
							<span class="num">{fmtRate(t.price)}</span>
							<span class="num" class:up={t.change_24h > 0} class:down={t.change_24h < 0}>{pct(t.change_24h)}</span>
						</a>
					{/each}
				{/if}
				<p class="note fine">Prices in CWU, the exchange's trading unit. You never hold CWU: a swap takes your money at one bank and pays you at another.</p>
			</aside>
		</div>
	</div>
</section>

<style>
	.swap {
		display: flex;
		justify-content: space-between;
		align-items: center;
		gap: 12px;
		padding: 10px 0;
		border-top: 1px solid var(--line);
		color: var(--ink);
		text-decoration: none;
	}
	.swap:hover b {
		text-decoration: underline;
	}
	.cols {
		display: grid;
		grid-template-columns: minmax(0, 1fr) 340px;
		gap: 16px;
		align-items: start;
		margin-top: 20px;
	}
	.stack {
		display: grid;
		gap: 16px;
	}
	.panel {
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
		padding: 16px;
	}
	.ph {
		display: flex;
		justify-content: space-between;
		align-items: center;
		gap: 12px;
		margin-bottom: 8px;
	}
	.ph h2 {
		margin: 0;
	}
	.country {
		display: grid;
		grid-template-columns: auto minmax(0, 1fr) auto auto;
		gap: 14px;
		align-items: center;
		padding: 12px;
		margin: 0 -8px;
		border-radius: 10px;
		color: var(--ink);
		text-decoration: none;
	}
	.country:hover {
		background: var(--panel2);
	}
	.flag {
		width: 40px;
		height: 40px;
		border-radius: 10px;
		display: grid;
		place-items: center;
		background: var(--mint);
		color: var(--mintink);
		font: 700 14px 'Space Grotesk', sans-serif;
	}
	.cn {
		line-height: 1.4;
	}
	.prog {
		display: grid;
		gap: 4px;
		justify-items: end;
		text-align: right;
	}
	.dots {
		display: flex;
		gap: 4px;
	}
	.dots i {
		width: 18px;
		height: 6px;
		border-radius: 3px;
		background: var(--line);
	}
	.dots i.on {
		background: var(--acc);
	}
	.go {
		color: var(--acc);
		font-weight: 600;
		font-size: 14px;
	}
	.app {
		display: flex;
		justify-content: space-between;
		gap: 12px;
		align-items: start;
		padding: 12px 0;
		border-top: 1px solid var(--line);
	}
	.app p {
		margin: 4px 0 0;
	}
	.app form {
		margin: 0;
	}
	.w {
		display: grid;
		grid-template-columns: 52px auto 1fr 72px;
		gap: 10px;
		align-items: center;
		padding: 8px;
		margin: 0 -8px;
		border-radius: 8px;
		color: var(--ink);
		text-decoration: none;
		text-align: right;
	}
	.w b {
		text-align: left;
	}
	.w:hover {
		background: var(--panel2);
	}
	.fine {
		margin: 12px 0 0;
		font-size: 12px;
	}
	@media (max-width: 900px) {
		.cols {
			grid-template-columns: minmax(0, 1fr);
		}
		.country {
			grid-template-columns: auto minmax(0, 1fr);
		}
		.prog,
		.go {
			grid-column: 2;
			justify-items: start;
			text-align: left;
		}
	}
</style>
