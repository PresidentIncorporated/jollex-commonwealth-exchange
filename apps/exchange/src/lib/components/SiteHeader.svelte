<script lang="ts">
	// The public site's header and tabs. Also used on the exchange pages for visitors (signed out),
	// so the Exchange tab looks like any other tab.
	import { menuPath, once } from '$lib/tabs.svelte';
	import { scrollFade } from '$lib/scrollFade';

	let { user }: { user: { email: string } | null } = $props();

	const tabs = [
		{ href: '/', label: 'Overview' },
		{ href: '/markets', label: 'Markets' },
		{ href: '/exchange', label: 'Exchange' },
		{ href: '/members', label: 'Members' },
		{ href: '/reserve', label: 'Reserve' },
		{ href: '/rules', label: 'Rules' },
		{ href: '/join', label: 'Join' },
		{ href: '/developers', label: 'API' },
		{ href: '/theme-preview', label: 'Branding studio' }
	];

	const active = (href: string) =>
		href === '/' ? menuPath() === '/' : menuPath() === href || menuPath().startsWith(href + '/');
</script>

<a class="skip" href="#main">Skip to content</a>

<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
<header class="top" onclick={once}>
	<div class="wrap bar">
		<a class="brand" href="/" aria-label="Jollex Commonwealth Exchange, home">
			<img class="mark" src="/jex-logo.svg" alt="" width="40" height="40" />
			<span class="name">Jollex Commonwealth Exchange</span>
		</a>
		<div class="who">
			{#if user}
				<a class="btn sm" href="/exchange" title={user.email}>Open the exchange</a>
			{:else}
				<a class="btn ghost sm" href="/signin">Sign in</a>
			{/if}
		</div>
	</div>
	<nav class="wrap tabs fade-x" aria-label="Main" use:scrollFade>
		{#each tabs as t}
			<a href={t.href} aria-current={active(t.href) ? 'page' : undefined}>{t.label}</a>
		{/each}
	</nav>
</header>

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
		background: var(--bg);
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
		letter-spacing: -0.01em;
	}
	.mark {
		width: 40px;
		height: 40px;
		flex: none;
	}
	.who {
		display: flex;
		align-items: center;
		gap: 8px;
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
	.tabs a:hover {
		color: var(--ink);
	}
	.tabs a[aria-current='page'] {
		color: var(--ink);
		border-bottom-color: var(--acc);
	}
	@media (max-width: 600px) {
		.name {
			font-size: 15px;
		}
	}
	@media (max-width: 460px) {
		.name {
			display: none;
		}
	}
</style>
