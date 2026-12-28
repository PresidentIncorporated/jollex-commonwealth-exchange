<script lang="ts">
	import { tick, type Snippet } from 'svelte';
	import type { NationTheme } from '@jex/core';
	import TabContent from '$lib/components/TabContent.svelte';
	import { menuPath, once } from '$lib/tabs.svelte';
	import { afterNavigate } from '$app/navigation';

	interface Item {
		href: string;
		label: string;
		badge?: number;
	}
	let {
		theme,
		items,
		area,
		email,
		role,
		switchTo,
		signoutAction,
		children
	}: {
		theme: NationTheme;
		items: Item[];
		/** Shown under the bank name, e.g. "Central bank console". */
		area?: string;
		email?: string | null;
		role?: string | null;
		switchTo?: { href: string; label: string } | null;
		signoutAction: string;
		children: Snippet;
	} = $props();

	// The content area is the scroll container, so start each new page at its top
	// (the browser only does this for the window).
	let main: HTMLElement | undefined = $state();
	afterNavigate(({ from, to, type }) => {
		if (!main || type === 'enter' || to?.url.hash) return;
		if (from?.url.pathname !== to?.url.pathname) main.scrollTo({ top: 0 });
	});

	// The first item is the area's home page: it only matches exactly.
	const here = (href: string) =>
		menuPath() === href || (href !== items[0]?.href && menuPath().startsWith(href + '/'));

	// When the menu runs across the top (top-nav layout, or a narrow screen) and the tabs don't
	// all fit, the ones that don't go into a "More" pop-up instead of a scrollbar.
	let nav: HTMLElement | undefined = $state();
	let measure: HTMLElement | undefined = $state();
	let fit = $state(Infinity);
	let moreOpen = $state(false);
	const shown = $derived(items.slice(0, fit));
	const hidden = $derived(items.slice(fit));
	const hiddenBadges = $derived(hidden.reduce((s, it) => s + (it.badge ?? 0), 0));
	const hiddenHere = $derived(hidden.some((it) => here(it.href)));

	function relayout() {
		if (!nav || !measure) return;
		if (getComputedStyle(nav).display !== 'flex') {
			fit = Infinity; // the sidebar lists every tab, one under another
			return;
		}
		const gap = parseFloat(getComputedStyle(nav).columnGap) || 0;
		const widths = [...measure.children].map((e) => e.getBoundingClientRect().width + gap);
		const moreWidth = widths.pop() ?? 0;
		const avail = nav.clientWidth;
		if (widths.reduce((a, b) => a + b, 0) <= avail) {
			fit = Infinity;
			return;
		}
		let used = moreWidth;
		let k = 0;
		while (k < widths.length && used + widths[k] <= avail) used += widths[k++];
		fit = k;
	}

	$effect(() => {
		if (!nav) return;
		const ro = new ResizeObserver(() => relayout());
		ro.observe(nav);
		return () => ro.disconnect();
	});
	// Tabs can change (badges, pages); measure again after they render.
	$effect(() => {
		void items.map((it) => it.label + (it.badge ?? '')).join();
		void theme.layout;
		tick().then(relayout);
	});
	afterNavigate(() => (moreOpen = false));

	function closeOnOutside(node: HTMLElement) {
		const onDoc = (e: Event) => {
			if (moreOpen && !node.contains(e.target as Node)) moreOpen = false;
		};
		const onKey = (e: KeyboardEvent) => {
			if (e.key === 'Escape' && moreOpen) {
				moreOpen = false;
				node.querySelector('button')?.focus();
			}
		};
		document.addEventListener('pointerdown', onDoc);
		document.addEventListener('keydown', onKey);
		return { destroy: () => (document.removeEventListener('pointerdown', onDoc), document.removeEventListener('keydown', onKey)) };
	}
</script>

<div class="shell" class:top={theme.layout === 'top-nav'}>
	<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_noninteractive_element_interactions -->
	<aside class="side" onclick={once}>
		<div class="brand">
			<b>{theme.displayName}</b>
			{#if area}<span>{area}</span>{:else if theme.tagline}<span>{theme.tagline}</span>{/if}
		</div>
		<nav aria-label="Main" bind:this={nav}>
			{#each shown as it}
				<a href={it.href} aria-current={here(it.href) ? 'page' : undefined}>
					{it.label}
					{#if it.badge}<span class="badge">{it.badge}</span>{/if}
				</a>
			{/each}
			{#if hidden.length}
				<div class="more" use:closeOnOutside>
					<button type="button" class="more-btn" class:current={hiddenHere} aria-expanded={moreOpen} aria-haspopup="true" onclick={() => (moreOpen = !moreOpen)}>
						More <span aria-hidden="true">▾</span>
						{#if hiddenBadges}<span class="badge">{hiddenBadges}</span>{/if}
					</button>
					{#if moreOpen}
						<div class="pop" role="menu">
							{#each hidden as it}
								<a role="menuitem" href={it.href} aria-current={here(it.href) ? 'page' : undefined}>
									{it.label}
									{#if it.badge}<span class="badge">{it.badge}</span>{/if}
								</a>
							{/each}
						</div>
					{/if}
				</div>
			{/if}
			<!-- Invisible copy of every tab (and the More button), used to measure what fits. -->
			<div class="measure" aria-hidden="true" inert bind:this={measure}>
				<!-- svelte-ignore a11y_missing_attribute -->
				{#each items as it}<a>{it.label}{#if it.badge}<span class="badge">{it.badge}</span>{/if}</a>{/each}
				<span class="more-btn">More ▾{#if items.some((i) => i.badge)}<span class="badge">0</span>{/if}</span>
			</div>
		</nav>
		<div class="foot">
			{#if switchTo}<a class="switch" href={switchTo.href}>{switchTo.label}</a>{/if}
			{#if email}
				<div class="who">
					<span title={email}>{email}</span>
					{#if role}<small>{role}</small>{/if}
				</div>
				<form method="POST" action={signoutAction}><button class="out">Sign out</button></form>
			{/if}
		</div>
	</aside>
	<!-- Only this area scrolls: the menu, bank name and sign-out stay where they are. -->
	<main class="main" id="main" bind:this={main}>
		<div class="page">
			<TabContent tabs={items}>{@render children()}</TabContent>
			<p class="jex">Hosted on the Jollex Commonwealth Exchange.</p>
		</div>
	</main>
</div>

<style>
	/* A fixed frame: the page itself never scrolls (see .bank:has(.shell) in the bank layout). */
	.shell {
		flex: 1;
		min-height: 0;
		display: grid;
		grid-template-columns: 250px minmax(0, 1fr);
		grid-template-rows: minmax(0, 1fr);
	}
	.side {
		min-height: 0;
		overflow: hidden;
		display: flex;
		flex-direction: column;
		background: var(--n-primary);
		color: var(--n-on-primary);
	}
	.brand {
		padding: 20px 18px 14px;
	}
	.brand b {
		display: block;
		font: 700 19px/1.2 var(--n-font-heading);
	}
	.brand span {
		display: block;
		font-size: 13px;
		opacity: 0.8;
		margin-top: 2px;
	}
	nav {
		flex: 1;
		overflow-y: auto;
		padding: 4px 10px;
	}
	nav a {
		display: flex;
		justify-content: space-between;
		align-items: center;
		padding: calc(9px * var(--n-density)) 12px;
		margin-bottom: 2px;
		border-radius: var(--n-radius);
		color: inherit;
		text-decoration: none;
		font-weight: 600;
		font-size: 15px;
		opacity: 0.85;
	}
	nav a:hover {
		opacity: 1;
		background: color-mix(in srgb, var(--n-on-primary) 10%, transparent);
	}
	nav a[aria-current='page'] {
		opacity: 1;
		background: color-mix(in srgb, var(--n-on-primary) 18%, transparent);
	}
	.badge {
		font-size: 12px;
		min-width: 22px;
		text-align: center;
		padding: 0 6px;
		border-radius: 99px;
		background: #b42318;
		color: #fff;
	}
	.foot {
		padding: 12px 16px 16px;
		border-top: 1px solid color-mix(in srgb, var(--n-on-primary) 20%, transparent);
		font-size: 13px;
	}
	.switch {
		display: block;
		color: inherit;
		font-weight: 600;
		margin-bottom: 10px;
	}
	.who span {
		display: block;
		overflow: hidden;
		text-overflow: ellipsis;
		white-space: nowrap;
	}
	.who small {
		opacity: 0.8;
		text-transform: capitalize;
	}
	.out {
		margin-top: 8px;
		background: transparent;
		color: inherit;
		border: 1px solid color-mix(in srgb, var(--n-on-primary) 45%, transparent);
		border-radius: var(--n-radius);
		padding: 6px 12px;
		font: 600 13px var(--n-font-body);
		cursor: pointer;
	}
	.main {
		min-height: 0;
		overflow-y: auto;
		overscroll-behavior: contain;
		scrollbar-gutter: stable;
	}
	.page {
		padding: calc(28px * var(--n-density)) clamp(16px, 3vw, 40px) 40px;
		max-width: 1200px;
		width: 100%;
	}
	.jex {
		margin-top: 40px;
		font: 12px Inter, sans-serif;
		color: var(--muted);
	}
	nav {
		position: relative;
	}
	/* Only needed (and only shown to the measuring code) when the tabs run across the top. */
	.measure {
		display: none;
		position: absolute;
		top: 0;
		left: 0;
		gap: inherit;
		width: 0;
		height: 0;
		overflow: hidden;
		visibility: hidden;
		pointer-events: none;
		white-space: nowrap;
	}
	.top .measure {
		display: flex;
	}
	.measure a,
	.measure .more-btn {
		flex: none;
	}
	.more {
		position: relative;
		flex: none;
	}
	.more-btn {
		display: inline-flex;
		align-items: center;
		gap: 6px;
		padding: calc(9px * var(--n-density)) 12px;
		border: 0;
		border-radius: var(--n-radius);
		background: transparent;
		color: inherit;
		font: 600 15px var(--n-font-body);
		opacity: 0.85;
		cursor: pointer;
		white-space: nowrap;
	}
	.more-btn:hover,
	.more-btn[aria-expanded='true'] {
		opacity: 1;
		background: color-mix(in srgb, var(--n-on-primary) 10%, transparent);
	}
	.more-btn.current {
		opacity: 1;
		background: color-mix(in srgb, var(--n-on-primary) 18%, transparent);
	}
	.pop {
		position: absolute;
		top: calc(100% + 6px);
		right: 0;
		z-index: 20;
		min-width: 200px;
		max-height: 70vh;
		overflow-y: auto;
		padding: 6px;
		background: var(--n-surface);
		color: var(--n-ink);
		border: 1px solid var(--line);
		border-radius: var(--n-radius);
		box-shadow: 0 10px 30px rgb(0 0 0 / 0.18);
	}
	nav .pop a {
		display: flex;
		margin: 0;
		opacity: 1;
		color: var(--n-ink);
		white-space: nowrap;
	}
	nav .pop a:hover {
		background: color-mix(in srgb, var(--n-ink) 8%, transparent);
	}
	nav .pop a[aria-current='page'] {
		background: color-mix(in srgb, var(--n-primary) 16%, transparent);
	}
	/* Top navigation layout */
	.shell.top {
		grid-template-columns: minmax(0, 1fr);
		grid-template-rows: auto minmax(0, 1fr);
	}
	.top .side {
		overflow: visible;
		z-index: 2;
		flex-direction: row;
		align-items: center;
		gap: 12px;
		padding: 0 12px;
	}
	.top .brand {
		padding: 12px 6px;
	}
	.top nav {
		display: flex;
		overflow: visible;
		padding: 8px 0;
		gap: 2px;
		min-width: 0;
	}
	.top nav a {
		flex: none;
		margin: 0;
	}
	.top .foot {
		display: flex;
		align-items: center;
		gap: 12px;
		border: 0;
		padding: 8px 6px;
	}
	.top .switch {
		margin: 0;
	}
	.top .out {
		margin: 0;
	}
	.top .page {
		margin: 0 auto;
	}
	@media (max-width: 760px) {
		.shell,
		.shell.top {
			grid-template-columns: minmax(0, 1fr);
			grid-template-rows: auto minmax(0, 1fr);
		}
		.side,
		.top .side {
			overflow: visible;
			z-index: 2;
			flex-direction: column;
			align-items: stretch;
			gap: 0;
			padding: 0;
		}
		.brand,
		.top .brand {
			padding: 12px 16px 4px;
		}
		.measure {
			display: flex;
		}
		nav,
		.top nav {
			display: flex;
			overflow: visible;
			padding: 4px 10px 8px;
			gap: 2px;
		}
		nav a {
			flex: none;
			margin: 0;
		}
		.foot,
		.top .foot {
			display: flex;
			align-items: center;
			flex-wrap: wrap;
			gap: 10px;
			padding: 6px 16px 10px;
			border-top: 1px solid color-mix(in srgb, var(--n-on-primary) 20%, transparent);
		}
		.switch,
		.out {
			margin: 0;
		}
		.who {
			flex: 1;
		}
	}
</style>
