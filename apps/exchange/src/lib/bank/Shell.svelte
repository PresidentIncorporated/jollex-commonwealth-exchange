<script lang="ts">
	import type { Snippet } from 'svelte';
	import type { NationTheme } from '@jex/core';
	import { page } from '$app/state';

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

	// The first item is the area's home page: it only matches exactly.
	const here = (href: string) =>
		page.url.pathname === href || (href !== items[0]?.href && page.url.pathname.startsWith(href + '/'));
</script>

<div class="shell" class:top={theme.layout === 'top-nav'}>
	<aside class="side">
		<div class="brand">
			<b>{theme.displayName}</b>
			{#if area}<span>{area}</span>{:else if theme.tagline}<span>{theme.tagline}</span>{/if}
		</div>
		<nav aria-label="Main">
			{#each items as it}
				<a href={it.href} aria-current={here(it.href) ? 'page' : undefined}>
					{it.label}
					{#if it.badge}<span class="badge">{it.badge}</span>{/if}
				</a>
			{/each}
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
	<main class="main" id="main">
		{@render children()}
		<p class="jex">Hosted on the Jollex Commonwealth Exchange.</p>
	</main>
</div>

<style>
	.shell {
		display: grid;
		grid-template-columns: 250px minmax(0, 1fr);
		min-height: 100vh;
	}
	.side {
		position: sticky;
		top: 0;
		height: 100vh;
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
		padding: calc(28px * var(--n-density)) clamp(16px, 3vw, 40px) 40px;
		max-width: 1200px;
		width: 100%;
	}
	.jex {
		margin-top: 40px;
		font: 12px Inter, sans-serif;
		color: var(--muted);
	}
	/* Top navigation layout */
	.shell.top {
		grid-template-columns: minmax(0, 1fr);
		grid-template-rows: auto 1fr;
	}
	.top .side {
		position: sticky;
		height: auto;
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
		overflow-x: auto;
		padding: 8px 0;
		gap: 2px;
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
	.top .main {
		margin: 0 auto;
	}
	@media (max-width: 760px) {
		.shell {
			grid-template-columns: minmax(0, 1fr);
		}
		.side,
		.top .side {
			position: sticky;
			height: auto;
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
		nav,
		.top nav {
			display: flex;
			overflow-x: auto;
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
