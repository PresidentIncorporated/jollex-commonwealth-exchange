<script lang="ts">
	import { logoUrl } from '$lib/logos';
	import { goto } from '$app/navigation';
	import { TIER_RULES } from '@jex/core';
	import { cwu, formatUnits, tierLabel } from '$lib/format';
	import { fmtRate } from '$lib/rates';
	import Spark from '$lib/components/Spark.svelte';
	import { bankLinkAttrs } from '$lib/bankSite';
	import CrossRates from '$lib/components/CrossRates.svelte';

	let { data } = $props();

	let q = $state('');
	let tab = $state<'all' | 'gainers' | 'losers'>('all');
	let sort = $state<{ key: 'code' | 'price' | 'change' | 'volume' | 'depth'; dir: 1 | -1 }>({ key: 'volume', dir: -1 });

	const tick = $derived(new Map(data.tickers.map((t) => [t.code, t])));
	const rows = $derived.by(() => {
		const s = q.trim().toLowerCase();
		let r = data.markets.map((m) => {
			const t = tick.get(m.code);
			return { m, t, price: t?.price ?? 0, change: t?.change_24h ?? 0, volume: Number(t?.volume_24h_cwu ?? 0), depth: Number(m.cwu_reserve) };
		});
		if (s) r = r.filter(({ m }) => [m.code, m.name, m.nation_name, m.nation_code].some((x) => x.toLowerCase().includes(s)));
		if (tab === 'gainers') r = r.filter((x) => x.change > 0);
		if (tab === 'losers') r = r.filter((x) => x.change < 0);
		const k = sort.key;
		return r.sort((a, b) => (k === 'code' ? a.m.code.localeCompare(b.m.code) : (a[k] as number) - (b[k] as number)) * sort.dir || a.m.code.localeCompare(b.m.code));
	});
	const open = $derived(data.markets.filter((m) => m.status === 'active'));
	const vol = $derived(data.tickers.reduce((s, t) => s + Number(t.volume_24h_cwu), 0));
	const trades = $derived(data.tickers.reduce((s, t) => s + (t.trades_24h ?? 0), 0));
	const locked = $derived(data.markets.reduce((s, m) => s + BigInt(m.cwu_reserve), 0n));
	const movers = $derived([...data.tickers].sort((a, b) => Math.abs(b.change_24h) - Math.abs(a.change_24h)).slice(0, 3));
	const pct = (n: number) => `${n > 0 ? '+' : ''}${n.toFixed(2)}%`;
	function by(key: typeof sort.key) {
		sort = { key, dir: sort.key === key ? (-sort.dir as 1 | -1) : key === 'code' ? 1 : -1 };
	}
	const arrow = (key: string) => (sort.key === key ? (sort.dir === 1 ? ' ↑' : ' ↓') : '');
	const ratesFor = $derived(open.length > 1 ? open : []);
</script>

<svelte:head><title>{data.user ? 'Markets' : 'Exchange'} · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<div class="head">
			<div>
				<h1>{data.user ? 'Markets' : 'Exchange'}</h1>
				<p class="lede">{data.user ? 'Every member currency, priced in Commonwealth Units (CWU).' : 'Live prices for every member currency in Commonwealth Units (CWU), with 24-hour moves and charts.'}</p>
			</div>
			<a class="btn" href={data.user ? '/swap' : '/signin?next=/swap'}>{data.user ? 'Swap currencies' : 'Sign in to swap'}</a>
		</div>
		{#if data.dbError}<p class="error">{data.dbError}</p>{/if}

		<div class="kpis">
			<div class="kpi"><span>Markets open</span><b class="num">{open.length}<small>&nbsp;/ {data.markets.length}</small></b></div>
			<div class="kpi"><span>24h volume</span><b class="num">{cwu(BigInt(Math.round(vol)), 0)}<small>&nbsp;CWU</small></b></div>
			<div class="kpi"><span>24h trades</span><b class="num">{trades.toLocaleString('en-GB')}</b></div>
			<div class="kpi"><span>CWU in jars</span><b class="num">{cwu(locked, 0)}</b></div>
			{#if data.reserve}<div class="kpi"><span>Left in the Reserve</span><b class="num">{cwu(data.reserve, 0)}</b></div>{/if}
		</div>

		{#if movers.length}
			<div class="movers">
				{#each movers as t}
					<a class="mover" href="/exchange/{t.code}">
						<span class="code">{t.code}<small>/CWU</small></span>
						<span class="num">{fmtRate(t.price)}</span>
						<span class="num" class:up={t.change_24h > 0} class:down={t.change_24h < 0}>{pct(t.change_24h)}</span>
						<Spark points={t.spark} width={120} height={34} />
					</a>
				{/each}
			</div>
		{/if}

		<div class="panel">
			<div class="tools">
				<div class="tabs" role="tablist">
					{#each [['all', 'All'], ['gainers', 'Gainers'], ['losers', 'Losers']] as [k, l]}
						<button role="tab" aria-selected={tab === k} class:on={tab === k} onclick={() => (tab = k as typeof tab)}>{l}</button>
					{/each}
				</div>
				<input class="search" type="search" placeholder="Search currency or country" bind:value={q} aria-label="Search markets" />
			</div>
			{#if data.markets.length === 0}
				<div class="empty"><b>No markets yet</b>The first jars open when the founding members join.</div>
			{:else if rows.length === 0}
				<div class="empty"><b>No matches</b>Try another search.</div>
			{:else}
				<div class="scroll">
					<table class="mk">
						<thead>
							<tr>
								<th><button onclick={() => by('code')}>Market{arrow('code')}</button></th>
								<th class="n"><button onclick={() => by('price')}>Price (CWU){arrow('price')}</button></th>
								<th class="n"><button onclick={() => by('change')}>24h{arrow('change')}</button></th>
								<th class="n hide-s"><button onclick={() => by('volume')}>24h volume{arrow('volume')}</button></th>
								<th class="n hide-s"><button onclick={() => by('depth')}>Jar depth{arrow('depth')}</button></th>
								<th class="hide-m">Last 30 moves</th>
								<th class="hide-m">Level</th>
								<th></th>
							</tr>
						</thead>
						<tbody>
							{#each rows as { m, t, price, change } (m.code)}
								<tr onclick={() => goto(`/exchange/${m.code}`)}>
									<td>
										<a class="mkt" href="/exchange/{m.code}" onclick={(e) => e.stopPropagation()}>
											<span class="sym">{#if logoUrl(data.logos, m.code)}<img src={logoUrl(data.logos, m.code)} alt="" />{:else}{m.symbol}{/if}</span>
											<span><b>{m.code}</b><span class="note">/CWU</span><br /><span class="note">{m.nation_name}</span></span>
										</a>
										{#if m.is_sandbox}<span class="pill warn">Test</span>{/if}
										{#if data.bankSites[m.nation_code]}
											<a class="bank" href={data.bankSites[m.nation_code]} {...bankLinkAttrs(data.bankSites[m.nation_code])} onclick={(e) => e.stopPropagation()} title="{m.nation_name}'s central bank">Bank ↗</a>
										{/if}
									</td>
									<td class="n num">{t ? fmtRate(price) : '–'}</td>
									<td class="n num" class:up={change > 0} class:down={change < 0}>{t ? pct(change) : '–'}</td>
									<td class="n num hide-s">{t ? cwu(t.volume_24h_cwu, 0) : '–'}</td>
									<td class="n num hide-s">{formatUnits(m.currency_reserve, m.decimals, 0)} {m.code}<br /><span class="note">{cwu(m.cwu_reserve, 0)} CWU</span></td>
									<td class="hide-m"><Spark points={t?.spark ?? []} /></td>
									<td class="hide-m"><span class="pill" class:warn={m.tier === 'suspended' || m.tier === 'probation'}>{tierLabel(m.tier)}</span><br /><span class="note">limit {cwu(TIER_RULES[m.tier].tradingLimit, 0)}</span></td>
									<td class="n">
										{#if m.status === 'active'}<a class="btn ghost trade" href="/swap?from={m.code}" onclick={(e) => e.stopPropagation()}>Swap</a>{:else}<span class="pill warn" title={m.paused_reason ?? ''}>Paused</span>{/if}
									</td>
								</tr>
							{/each}
						</tbody>
					</table>
				</div>
			{/if}
		</div>

		<h2>Cross rates</h2>
		{#if ratesFor.length > 1}
			<div class="panel pad"><CrossRates markets={ratesFor} /></div>
		{:else}
			<div class="empty"><b>No cross rates yet</b>They appear once two currencies have open jars.</div>
		{/if}
		{#if data.isAdmin}<p class="note admin-note">As a JEX admin you also see test jars. <a href="/admin/jars">Manage jars</a></p>{/if}
	</div>
</section>

<style>
	.head {
		display: flex;
		align-items: flex-end;
		justify-content: space-between;
		gap: 12px;
		flex-wrap: wrap;
	}
	.head p {
		margin: 0;
	}
	.kpis {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(160px, 1fr));
		gap: 1px;
		background: var(--line);
		border: 1px solid var(--line);
		border-radius: 12px;
		overflow: hidden;
		margin: 20px 0;
	}
	.kpi {
		background: var(--panel);
		padding: 14px 16px;
		display: grid;
		gap: 2px;
	}
	.kpi span {
		font-size: 12px;
		color: var(--ink2);
		text-transform: uppercase;
		letter-spacing: 0.04em;
	}
	.kpi b {
		font: 600 22px 'Space Grotesk', sans-serif;
	}
	.kpi small {
		font-size: 13px;
		color: var(--ink2);
		font-weight: 500;
	}
	.movers {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
		gap: 12px;
		margin-bottom: 20px;
	}
	.mover {
		display: grid;
		grid-template-columns: 1fr auto;
		gap: 2px 12px;
		align-items: center;
		padding: 14px 16px;
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
		color: var(--ink);
		text-decoration: none;
	}
	.mover:hover {
		border-color: var(--ink2);
	}
	.mover :global(svg) {
		grid-row: 1 / span 3;
		grid-column: 2;
	}
	.code {
		font: 700 16px 'Space Grotesk', sans-serif;
	}
	.code small {
		color: var(--ink2);
		font-weight: 500;
	}
	.panel {
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
		overflow: hidden;
	}
	.panel.pad {
		padding: 8px 12px;
	}
	.panel .empty {
		border: 0;
		border-radius: 0;
	}
	.tools {
		display: flex;
		justify-content: space-between;
		align-items: center;
		gap: 12px;
		padding: 10px 12px;
		border-bottom: 1px solid var(--line);
		flex-wrap: wrap;
	}
	.tabs {
		display: flex;
		gap: 4px;
	}
	.tabs button {
		background: none;
		border: 0;
		color: var(--ink2);
		font: 600 14px Inter, sans-serif;
		padding: 6px 12px;
		border-radius: 8px;
		cursor: pointer;
	}
	.tabs button.on {
		background: var(--panel2);
		color: var(--ink);
	}
	.search {
		background: var(--bg);
		border: 1px solid var(--line);
		color: var(--ink);
		border-radius: 8px;
		padding: 8px 12px;
		font: 14px Inter, sans-serif;
		width: min(280px, 100%);
	}
	.mk th button {
		all: unset;
		cursor: pointer;
	}
	.mk tbody tr {
		cursor: pointer;
	}
	.mk tbody tr:hover {
		background: var(--panel2);
	}
	.mk td {
		vertical-align: middle;
	}
	.mk tr:last-child td {
		border-bottom: 0;
	}
	.bank {
		margin-left: 8px;
		font-size: 13px;
		font-weight: 600;
		color: var(--acc);
		text-decoration: none;
		white-space: nowrap;
	}
	.bank:hover {
		text-decoration: underline;
	}
	.mkt {
		display: inline-flex;
		gap: 10px;
		align-items: center;
		color: var(--ink);
		text-decoration: none;
		line-height: 1.3;
	}
	.sym img {
		width: 100%;
		height: 100%;
		object-fit: cover;
		border-radius: inherit;
	}
	.sym {
		overflow: hidden;
		width: 32px;
		height: 32px;
		border-radius: 50%;
		display: grid;
		place-items: center;
		background: var(--panel2);
		border: 1px solid var(--line);
		font: 700 13px 'Space Grotesk', sans-serif;
		flex: none;
	}
	.trade {
		min-height: 30px !important;
		padding: 0 12px;
	}
	h2 {
		margin-top: 32px;
	}
	@media (max-width: 900px) {
		.hide-m {
			display: none;
		}
	}
	@media (max-width: 600px) {
		.hide-s {
			display: none;
		}
		.kpis {
			grid-template-columns: 1fr 1fr;
		}
		/* An odd last tile fills the row instead of leaving an empty grey cell. */
		.kpi:last-child:nth-child(odd) {
			grid-column: 1 / -1;
		}
	}
	.admin-note {
		margin-top: 12px;
	}
</style>
