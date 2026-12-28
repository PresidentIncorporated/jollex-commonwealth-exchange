<script lang="ts">
	import { bankLinkAttrs } from '$lib/bankSite';
	import { logoUrl } from '$lib/logos';
	import { TIER_RULES } from '@jex/core';
	import { cwu, date, formatUnits, tierLabel } from '$lib/format';
	import { fmtRate } from '$lib/rates';
	import PriceChart from '$lib/components/PriceChart.svelte';
	import SwapPanel from '$lib/components/SwapPanel.svelte';

	let { data } = $props();
	const m = $derived(data.market);
	const t = $derived(data.tickers.find((x) => x.code === m.code));
	const price = $derived(t?.price ?? data.points.at(-1)?.[1] ?? 0);
	const change = $derived(t?.change_24h ?? 0);
	const paidIn = $derived(BigInt(m.paid_in_cwu));
	const limit = $derived(TIER_RULES[m.tier].tradingLimit);
	const used = $derived(limit ? Number((paidIn * 10000n) / limit) / 100 : 0);
	const others = $derived(data.markets.filter((x) => x.code !== m.code && x.status === 'active'));
	// The ticket: sell this currency for the first other open one (the user can change it).
	let from = $state('');
	let to = $state('');
	$effect.pre(() => {
		from = m.code;
		to = others[0]?.code ?? '';
	});
	const pct = (n: number) => `${n > 0 ? '+' : ''}${n.toFixed(2)}%`;
	const hi = $derived(data.points.length ? Math.max(...data.points.filter((p) => p[0] > Date.now() - 864e5).map((p) => p[1]), price) : price);
	const lo = $derived(data.points.length ? Math.min(...data.points.filter((p) => p[0] > Date.now() - 864e5).map((p) => p[1]), price) : price);
</script>

<svelte:head><title>{m.code}/CWU {fmtRate(price)} · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<p class="crumb"><a href="/exchange">{data.user ? 'Markets' : 'Exchange'}</a> / {m.code}</p>
		<div class="top">
			<div class="id">
				<span class="sym">{#if logoUrl(data.logos, m.code)}<img src={logoUrl(data.logos, m.code)} alt="" />{:else}{m.symbol}{/if}</span>
				<div>
					<h1>{m.code}<span>/CWU</span></h1>
					<p class="note">
						{m.name} · {m.nation_name}{#if m.is_sandbox}{' '}<span class="pill warn">Test</span>{/if}
						{#if data.bankSite}· <a href={data.bankSite} {...bankLinkAttrs(data.bankSite)}>Visit its central bank{data.bankSite.startsWith('/') ? ' →' : ' ↗'}</a>{/if}
					</p>
				</div>
			</div>
			<div class="quote">
				<b class="num">{fmtRate(price)}</b>
				<span class="num" class:up={change > 0} class:down={change < 0}>{pct(change)} 24h</span>
			</div>
			<dl class="strip">
				<div><dt>24h high</dt><dd class="num">{fmtRate(hi)}</dd></div>
				<div><dt>24h low</dt><dd class="num">{fmtRate(lo)}</dd></div>
				<div><dt>24h volume</dt><dd class="num">{cwu(data.volume, 0)} CWU</dd></div>
				<div><dt>24h trades</dt><dd class="num">{data.trades}</dd></div>
				<div><dt>Status</dt><dd>{#if m.status === 'active'}<span class="up">● Open</span>{:else}<span class="down">● Paused</span>{/if}</dd></div>
			</dl>
		</div>
		{#if m.status !== 'active' && m.paused_reason}<p class="error">Paused: {m.paused_reason}</p>{/if}

		<div class="grid">
			<div class="panel chart">
				<PriceChart points={data.points} code={m.code} />
			</div>
			<aside class="panel ticket">
				<h2>Swap</h2>
				{#if !data.user}
					<p class="note">Sign in to swap {m.code} for another member currency. Prices here are live.</p>
					<p><a class="btn" href="/signin?next={encodeURIComponent(`/exchange/${m.code}`)}">Sign in to swap</a></p>
					<p class="note">New here? <a href="/signup">Create an account</a>.</p>
				{:else if others.length}
					<SwapPanel markets={data.markets} bind:from bind:to />
				{:else}
					<p class="note">Swaps need a second open market.</p>
				{/if}
			</aside>

			<div class="lower">
			<div class="panel">
				<h2>The {m.code} jar</h2>
				<dl class="facts">
					<dt>{m.code} in the jar</dt><dd class="num">{formatUnits(m.currency_reserve, m.decimals, m.decimals)} {m.code}</dd>
					<dt>CWU in the jar</dt><dd class="num">{cwu(m.cwu_reserve, 2)}</dd>
					<dt>Starting CWU</dt><dd class="num">{cwu(m.starting_cwu, 0)} <span class="note">(at most a quarter can be paid out)</span></dd>
					<dt>Paid-in CWU</dt><dd class="num">{cwu(m.paid_in_cwu, 2)} <span class="note">(what sellers can take)</span></dd>
					<dt>Fee</dt><dd>{(m.fee_bps / 100).toFixed(2)}% per swap, kept in the jar</dd>
					<dt>Opened</dt><dd>{date(m.opened_at)}</dd>
				</dl>
			</div>
			<div class="panel">
				<h2>Trading limit</h2>
				{#if limit === null}
				<p class="note">{m.nation_name} is at the <b>{tierLabel(m.tier)}</b> level: no limit on how much CWU can be paid in.</p>
				<p class="note num">{cwu(paidIn, 0)} CWU paid in</p>
				{:else}
				<p class="note">{m.nation_name} is at the <b>{tierLabel(m.tier)}</b> level: up to {cwu(limit, 0)} CWU can be paid in. At the cap, buying {m.code} pauses.</p>
				<div class="bar" role="meter" aria-valuemin="0" aria-valuemax="100" aria-valuenow={used} aria-label="Share of the trading limit used"><span style="width:{Math.min(used, 100)}%"></span></div>
				<p class="note num">{used.toFixed(2)}% used · {cwu(paidIn, 0)} of {cwu(limit, 0)} CWU</p>
				{/if}
			</div>
			</div>
		</div>
	</div>
</section>

<style>
	.crumb {
		font-size: 13px;
		color: var(--ink2);
		margin-bottom: 10px;
	}
	.top {
		display: flex;
		align-items: center;
		gap: 16px 32px;
		flex-wrap: wrap;
		padding-bottom: 16px;
		border-bottom: 1px solid var(--line);
		margin-bottom: 16px;
	}
	.id {
		display: flex;
		gap: 12px;
		align-items: center;
	}
	.id h1 {
		margin: 0;
	}
	.id h1 span {
		color: var(--ink2);
		font-weight: 500;
	}
	.id p {
		margin: 0;
	}
	.sym img {
		width: 100%;
		height: 100%;
		object-fit: cover;
		border-radius: inherit;
	}
	.sym {
		overflow: hidden;
		width: 44px;
		height: 44px;
		border-radius: 50%;
		display: grid;
		place-items: center;
		background: var(--panel2);
		border: 1px solid var(--line);
		font: 700 17px 'Space Grotesk', sans-serif;
	}
	.quote {
		display: grid;
	}
	.quote b {
		font: 600 28px 'Space Grotesk', sans-serif;
	}
	.strip {
		display: flex;
		gap: 24px;
		margin: 0;
		flex-wrap: wrap;
	}
	.strip dt {
		font-size: 12px;
		color: var(--ink2);
	}
	.strip dd {
		margin: 0;
		font-weight: 600;
	}
	/* Chart with the jar facts under it on the left, the swap ticket on the right. */
	.grid {
		display: grid;
		grid-template-columns: minmax(0, 1fr) 360px;
		grid-template-rows: auto 1fr;
		grid-template-areas: 'chart ticket' 'lower ticket';
		gap: 16px;
		align-items: start;
	}
	.chart {
		grid-area: chart;
	}
	.ticket {
		grid-area: ticket;
	}
	.lower {
		grid-area: lower;
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(260px, 1fr));
		gap: 16px;
		align-items: start;
	}
	.panel {
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
		padding: 16px;
	}
	.panel h2 {
		margin-top: 0;
	}
	.bar {
		height: 8px;
		border-radius: 99px;
		background: var(--panel2);
		overflow: hidden;
		margin: 12px 0 8px;
	}
	.bar span {
		display: block;
		height: 100%;
		background: var(--acc);
	}
	@media (max-width: 960px) {
		.grid {
			grid-template-columns: minmax(0, 1fr);
			grid-template-rows: auto;
			grid-template-areas: 'chart' 'ticket' 'lower';
		}
	}
</style>
