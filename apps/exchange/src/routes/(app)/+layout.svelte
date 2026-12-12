<script lang="ts">
	import '../../app.css';
	import { page } from '$app/state';
	import type { Snippet } from 'svelte';

	let { children, data }: { children: Snippet; data: { user: { email: string; is_admin: boolean; is_maintainer: boolean }; hasOpenApplication: boolean } } = $props();

	const items = $derived([
		{ href: '/account', label: 'Your account' },
		{ href: '/exchange', label: 'Exchange' },
		{ href: '/resources', label: 'Resources' },
		...(data.user.is_maintainer ? [{ href: '/status', label: 'Status' }] : []),
		...(data.user.is_admin
			? [
					{ href: '/admin/exchange', label: 'Exchange admin' },
					{ href: '/admin', label: 'Applications' }
				]
			: [])
	]);
	const p = $derived(page.url.pathname);
	// /admin/exchange has its own tab; every other /admin page belongs to Applications.
	const active = (href: string) =>
		href === '/admin' ? p === '/admin' || (p.startsWith('/admin/') && !p.startsWith('/admin/exchange')) : p === href || p.startsWith(href + '/');
</script>

<a class="skip" href="#main">Skip to content</a>

<header class="top">
	<div class="wrap bar">
		<a class="brand" href="/account" aria-label="JEX, your account">
			<img class="mark" src="/jex-logo.svg" alt="" width="40" height="40" />
			<span class="name">JEX</span>
		</a>
		<div class="who">
			<span class="email" title={data.user.email}>{data.user.email}</span>
			<form method="POST" action="/signout"><button class="btn ghost sm">Sign out</button></form>
		</div>
	</div>
	<nav class="wrap tabs" aria-label="Your account">
		{#each items as t}
			<a href={t.href} aria-current={active(t.href) ? 'page' : undefined}>{t.label}</a>
		{/each}
		<a class="out" href="/">Public site</a>
	</nav>
</header>

<main id="main">
	{@render children()}
</main>

<style>
	.skip {
		position: absolute;
		left: -9999px;
	}
	.skip:focus {
		left: 16px;
		top: 8px;
		z-index: 10;
		background: var(--bg);
		padding: 8px 12px;
	}
	.top {
		position: sticky;
		top: 0;
		z-index: 5;
		background: var(--panel);
		border-bottom: 1px solid var(--line);
		padding-inline: max(5vw, 16px);
	}
	.bar {
		display: flex;
		align-items: center;
		justify-content: space-between;
		gap: 12px;
		padding-top: 14px;
	}
	.brand {
		display: flex;
		align-items: center;
		gap: 10px;
		color: var(--ink);
		text-decoration: none;
		font: 700 18px 'Space Grotesk', sans-serif;
	}
	.mark {
		width: 40px;
		height: 40px;
		flex: none;
	}
	.who {
		display: flex;
		align-items: center;
		gap: 12px;
	}
	.who form {
		margin: 0;
	}
	.email {
		color: var(--ink2);
		font-size: 14px;
		overflow: hidden;
		text-overflow: ellipsis;
		white-space: nowrap;
		max-width: 240px;
	}
	.sm {
		min-height: 36px;
		padding: 0 12px;
		font-size: 14px;
	}
	.tabs {
		display: flex;
		gap: 4px;
		overflow-x: auto;
		scrollbar-width: none;
		margin-top: 8px;
	}
	.tabs a {
		flex: none;
		padding: 10px 14px 12px;
		color: var(--ink2);
		text-decoration: none;
		font-weight: 600;
		font-size: 15px;
		border-bottom: 3px solid transparent;
	}
	.tabs a[aria-current='page'] {
		color: var(--ink);
		border-bottom-color: var(--acc);
	}
	.tabs .out {
		margin-left: auto;
		font-weight: 500;
	}
	@media (max-width: 600px) {
		.email {
			display: none;
		}
	}
</style>
