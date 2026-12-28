<script lang="ts">
	import type { AdminLevel } from '$lib/adminLevel';
	import { logoUrl } from '$lib/logos';
	import { scrollFade } from '$lib/scrollFade';
	import '../../app.css';
	import { page } from '$app/state';
	import { fmtRate } from '$lib/rates';
	import type { Snippet } from 'svelte';
	import type { Ticker } from '$lib/types';
	import TabContent from '$lib/components/TabContent.svelte';
	import { menuPath, once } from '$lib/tabs.svelte';
	import SiteHeader from '$lib/components/SiteHeader.svelte';
	import SiteFooter from '$lib/components/SiteFooter.svelte';

	let {
		children,
		data
	}: {
		children: Snippet;
		data: {
			user: { email: string; is_admin: boolean; admin_level: AdminLevel | null; is_maintainer: boolean } | null;
			countries: { code: string; name: string }[];
			hasOpenApplication: boolean;
			tickers: Ticker[];
			logos: Record<string, number>;
		};
	} = $props();

	// Visitors (signed out) only see the markets; the rest needs a login.
	const main = $derived(
		data.user
			? [
					{ href: '/exchange', label: 'Markets' },
					{ href: '/swap', label: 'Swap' },
					{ href: '/banks', label: 'Banks' },
					{ href: '/account', label: 'Portfolio' },
					{ href: '/resources', label: 'Resources' }
				]
			: [
					{ href: '/exchange', label: 'Markets' },
					{ href: '/', label: 'About JEX' }
				]
	);
	const p = $derived(page.url.pathname);
	const at = $derived(menuPath());
	const on = (href: string) => at === href || at.startsWith(href + '/');
	const pct = (n: number) => `${n > 0 ? '+' : ''}${n.toFixed(2)}%`;
	// Two identical halves, each wide enough to fill the screen, so the tape loops without a gap.
	const half = $derived(data.tickers.length ? Array.from({ length: Math.ceil(10 / data.tickers.length) }, () => data.tickers).flat() : []);
	const tape = $derived([...half, ...half]);
	// Close an open menu after navigating.
	$effect(() => {
		p;
		document.querySelectorAll<HTMLDetailsElement>('.jx-top details[open]').forEach((d) => (d.open = false));
	});
	// Close an open menu on a click outside it or Escape.
	const closeMenus = (keep?: EventTarget | null) =>
		document.querySelectorAll<HTMLDetailsElement>('.jx-top details[open]').forEach((d) => {
			if (!(keep instanceof Node && d.contains(keep))) d.open = false;
		});
</script>

<svelte:window onclick={(e) => closeMenus(e.target)} onkeydown={(e) => e.key === 'Escape' && closeMenus()} />

<svelte:head><meta name="theme-color" content="#ffffff" /></svelte:head>

<div class="jx-app" class:visitor={!data.user}>
	{#if !data.user}
	<!-- Visitors see the public site's header, so "Exchange" is just another tab there. -->
	<SiteHeader user={null} />
	{:else}
	<a class="skip" href="#main">Skip to content</a>

	<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
	<header class="jx-top" onclick={once}>
		<div class="bar">
			<a class="brand" href="/exchange" aria-label="JEX markets">
				<img class="mark" src="/jex-logo.svg" alt="" width="30" height="30" />
				<span>JEX</span>
			</a>
			<nav class="main" aria-label="Exchange">
				{#each main as t}<a href={t.href} aria-current={on(t.href) ? 'page' : undefined}>{t.label}</a>{/each}
			</nav>
			<div class="right">
				{#if data.countries.length === 1}
					<a class="chip" href="/country/{data.countries[0].code}" aria-current={on('/country') ? 'page' : undefined} aria-label="Your country">
						<span class="flag">{data.countries[0].code}</span><span class="lbl"> Your country</span>
					</a>
				{:else if data.countries.length > 1}
					<details class="dd">
						<summary class="chip" class:cur={on('/country')}><span class="lbl">Your </span>countries ▾</summary>
						<div class="menu">
							{#each data.countries as c}<a href="/country/{c.code}"><span class="flag">{c.code}</span> {c.name}</a>{/each}
						</div>
					</details>
				{/if}
				{#if !data.user}
					<a class="chip" href="/signin?next={encodeURIComponent(p)}">Sign in</a>
					<a class="chip" href="/signup">Create an account</a>
				{:else}
				{#if data.user.is_admin}
					<a class="chip" href="/admin" aria-current={on('/admin') ? 'page' : undefined}>Admin</a>
				{/if}
				{#if data.user.is_maintainer}
					<a class="chip" href="/status" aria-current={on('/status') ? 'page' : undefined}>Status</a>
				{/if}
				<details class="dd">
					<summary class="me" aria-label="Your profile">{data.user.email.slice(0, 1).toUpperCase()}</summary>
					<div class="menu end">
						<span class="who">{data.user.email}</span>
						<a href="/account">Portfolio</a>
						<a href="/apply">Apply for your country</a>
						<a href="/">Public site</a>
						<form method="POST" action="/signout"><button>Sign out</button></form>
					</div>
				</details>
				{/if}
			</div>
		</div>
		<nav class="main mobile fade-x" aria-label="Exchange" use:scrollFade>
			{#each main as t}<a href={t.href} aria-current={on(t.href) ? 'page' : undefined}>{t.label}</a>{/each}
		</nav>
		{#if tape.length}
			<div class="tape" aria-label="Prices in CWU">
				<div class="roll" style="--n:{half.length}">
					{#each tape as t, i}
						<a href="/exchange/{t.code}" aria-hidden={i >= data.tickers.length ? 'true' : undefined} tabindex={i >= data.tickers.length ? -1 : undefined}>
							{#if logoUrl(data.logos, t.code)}<img class="lg" src={logoUrl(data.logos, t.code)} alt="" />{/if}
							<b>{t.code}</b>
							<span class="px">{fmtRate(t.price)}</span>
							<span class:up={t.change_24h > 0} class:down={t.change_24h < 0}>{pct(t.change_24h)}</span>
						</a>
					{/each}
				</div>
			</div>
		{/if}
	</header>
	{/if}

	<main id="main">
		<TabContent tabs={main}>{@render children()}</TabContent>
	</main>
	{#if !data.user}<SiteFooter />{/if}
</div>

<style>
	/* The signed-in area is an exchange terminal: light, dense, tabular numbers.
	   Pop-ups (<dialog>) keep the light proposal theme so long reading stays comfortable. */
	:global(body:has(.jx-app)) {
		--bg: #ffffff;
		--panel: #f7f8f9;
		--panel2: #eef1f3;
		--ink: #0b0c0c;
		--ink2: #5a6470;
		--line: #e2e6e9;
		--acc: #0a7a45;
		--up: #0a8a4e;
		--down: #d92d3a;
		--warn: #b42318;
		--mint: #b8f5d0;
		--mintink: #0b0c0c;
		color-scheme: light;
		background: var(--bg);
		color: var(--ink);
		font-size: 15px;
	}
	:global(.jx-app dialog) {
		--bg: #ffffff;
		--panel: #f5f7f6;
		--panel2: #eef1ef;
		--ink: #0b0c0c;
		--ink2: #4a504d;
		--line: #d9dedb;
		--acc: #0a7a45;
		--warn: #b42318;
		--mint: #b8f5d0;
		--mintink: #0b0c0c;
		color-scheme: light;
		font-size: 17px;
	}
	:global(.jx-app:not(.visitor) main .band) {
		padding-block: 24px 40px;
	}
	:global(.jx-app:not(.visitor) main h1) {
		font-size: clamp(24px, 3vw, 32px);
	}
	:global(.jx-app:not(.visitor) main h2) {
		font-size: 19px;
	}
	:global(.jx-app:not(.visitor) main .lede) {
		font-size: 16px;
		color: var(--ink2);
	}
	:global(.jx-app main .card),
	:global(.jx-app main .empty) {
		background: var(--panel);
		border-color: var(--line);
	}
	:global(.jx-app main .btn) {
		background: var(--acc);
		border-color: var(--acc);
		color: #ffffff;
		min-height: 40px;
		font-size: 14px;
	}
	:global(.jx-app main .btn.ghost) {
		background: transparent;
		border-color: var(--line);
		color: var(--ink);
	}
	:global(.jx-app main .btn.ghost:hover) {
		border-color: var(--ink2);
	}
	:global(.jx-app main .form input),
	:global(.jx-app main .form select),
	:global(.jx-app main .form textarea) {
		background: var(--bg);
		font-size: 15px;
	}
	:global(.jx-app main th) {
		font: 600 12px Inter, sans-serif;
		color: var(--ink2);
		text-transform: uppercase;
		letter-spacing: 0.04em;
	}
	:global(.jx-app main table) {
		font-size: 14px;
	}
	:global(.jx-app .up) {
		color: var(--up);
	}
	:global(.jx-app .down) {
		color: var(--down);
	}
	/* Status messages: keep clear of the buttons and lists around them. */
	:global(.jx-app p.ok),
	:global(.jx-app p.error) {
		margin: 14px 0;
		padding: 10px 14px;
		font-size: 14px;
	}
	:global(.jx-app .num) {
		font-variant-numeric: tabular-nums;
	}

	.skip {
		position: absolute;
		left: -9999px;
	}
	.skip:focus {
		left: 16px;
		top: 8px;
		z-index: 20;
		background: var(--panel);
		padding: 8px 12px;
	}
	.jx-top {
		position: sticky;
		top: 0;
		z-index: 10;
		background: color-mix(in srgb, var(--bg) 92%, transparent);
		backdrop-filter: blur(8px);
		border-bottom: 1px solid var(--line);
	}
	.bar {
		display: flex;
		align-items: center;
		gap: 24px;
		height: 56px;
		padding-inline: max(3vw, 14px);
	}
	.brand {
		display: flex;
		align-items: center;
		gap: 8px;
		color: var(--ink);
		text-decoration: none;
		font: 700 18px 'Space Grotesk', sans-serif;
	}
	.mark {
		width: 30px;
		height: 30px;
		border-radius: 6px;
		background: #fff;
	}
	.main {
		display: flex;
		gap: 2px;
	}
	.main a {
		padding: 8px 12px;
		border-radius: 8px;
		color: var(--ink2);
		text-decoration: none;
		font-weight: 600;
		font-size: 14px;
	}
	.main a:hover {
		color: var(--ink);
	}
	.main a[aria-current='page'] {
		color: var(--ink);
		background: var(--panel2);
	}
	.main.mobile {
		display: none;
	}
	.right {
		margin-left: auto;
		display: flex;
		align-items: center;
		gap: 8px;
	}
	.chip {
		display: inline-flex;
		align-items: center;
		gap: 6px;
		padding: 6px 12px;
		border: 1px solid var(--line);
		border-radius: 99px;
		color: var(--ink);
		text-decoration: none;
		font-size: 13px;
		font-weight: 600;
		cursor: pointer;
		list-style: none;
		white-space: nowrap;
		flex: none;
	}
	.chip::-webkit-details-marker {
		display: none;
	}
	.chip[aria-current='page'],
	.chip.cur {
		border-color: var(--acc);
		color: var(--acc);
	}
	.flag {
		font: 700 11px 'Space Grotesk', sans-serif;
		background: var(--panel2);
		border-radius: 4px;
		padding: 1px 5px;
		color: var(--ink);
	}
	.dd {
		position: relative;
	}
	.dd summary {
		list-style: none;
	}
	.dd summary::-webkit-details-marker {
		display: none;
	}
	.me {
		width: 32px;
		height: 32px;
		border-radius: 50%;
		display: grid;
		place-items: center;
		background: var(--mint);
		color: var(--mintink);
		font-weight: 700;
		cursor: pointer;
	}
	.menu {
		position: absolute;
		top: calc(100% + 8px);
		left: 0;
		min-width: 220px;
		z-index: 30;
		background: var(--bg);
		border: 1px solid var(--line);
		border-radius: 12px;
		padding: 6px;
		display: grid;
		box-shadow: 0 12px 32px rgb(16 24 32 / 0.12);
	}
	.menu.end {
		left: auto;
		right: 0;
	}
	.menu a,
	.menu button {
		display: flex;
		gap: 8px;
		align-items: center;
		padding: 8px 10px;
		border-radius: 8px;
		color: var(--ink);
		text-decoration: none;
		font: 500 14px Inter, sans-serif;
		background: none;
		border: 0;
		text-align: left;
		cursor: pointer;
		width: 100%;
	}
	.menu a:hover,
	.menu button:hover {
		background: var(--panel2);
	}
	.menu form {
		margin: 0;
		border-top: 1px solid var(--line);
		padding-top: 4px;
		margin-top: 4px;
	}
	.who {
		padding: 8px 10px;
		font-size: 13px;
		color: var(--ink2);
		overflow: hidden;
		text-overflow: ellipsis;
		white-space: nowrap;
		max-width: 260px;
	}
	.roll .lg {
		width: 16px;
		height: 16px;
		border-radius: 50%;
		object-fit: cover;
	}
	.tape {
		overflow: hidden;
		border-top: 1px solid var(--line);
		height: 32px;
		mask-image: linear-gradient(90deg, transparent, #000 4%, #000 96%, transparent);
	}
	.roll {
		display: flex;
		width: max-content;
		animation: roll calc(var(--n) * 6s + 12s) linear infinite;
	}
	.tape:has(:focus-visible) .roll {
		animation-play-state: paused;
	}
	.roll a {
		display: flex;
		gap: 8px;
		align-items: center;
		height: 32px;
		padding: 0 18px;
		color: var(--ink2);
		text-decoration: none;
		font-size: 13px;
		font-variant-numeric: tabular-nums;
		border-right: 1px solid var(--line);
	}
	.roll b {
		color: var(--ink);
	}
	.px {
		color: var(--ink);
	}
	@keyframes roll {
		to {
			transform: translateX(-50%);
		}
	}
	@media (prefers-reduced-motion: reduce) {
		.roll {
			animation: none;
		}
		.tape {
			overflow-x: auto;
		}
	}
	@media (max-width: 760px) {
		.bar .main {
			display: none;
		}
		.main.mobile {
			display: flex;
			overflow-x: auto;
			padding: 0 max(3vw, 14px) 8px;
		}
		.chip {
			padding: 5px 9px;
		}
		/* Room for every chip and the profile button on a phone: the flag says which country. */
		.chip .lbl {
			display: none;
		}
	}
</style>
