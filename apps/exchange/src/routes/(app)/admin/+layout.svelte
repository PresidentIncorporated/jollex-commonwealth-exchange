<script lang="ts">
	import { page } from '$app/state';
	import TabContent from '$lib/components/TabContent.svelte';
	import { menuPath, once } from '$lib/tabs.svelte';
	import { LEVEL_INFO, type AdminLevel } from '$lib/adminLevel';
	import { scrollFade } from '$lib/scrollFade';
	import type { Snippet } from 'svelte';
	let { children, data }: { children: Snippet; data: { pendingApplications: number } } = $props();
	const tabs = $derived([
		{ href: '/admin', label: 'Overview' },
		{ href: '/admin/countries', label: 'Countries' },
		{ href: '/admin/jars', label: 'Jars' },
		{ href: '/admin/swaps', label: 'Swaps' },
		{ href: '/admin/applications', label: 'Applications', count: data.pendingApplications },
		{ href: '/admin/connections', label: 'Connections' },
		{ href: '/admin/ledger', label: 'Ledger' },
		{ href: '/admin/team', label: 'Team' }
	]);
	const level = $derived(page.data.user?.admin_level as AdminLevel | null | undefined);
	const p = $derived(menuPath());
	const on = (href: string) => (href === '/admin' ? p === '/admin' : p === href || p.startsWith(href + '/'));
</script>

<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
<div class="adminbar" onclick={once}>
	<div class="wrap">
		<span class="ttl">Exchange admin</span>
		<nav class="fade-x" aria-label="Exchange admin" use:scrollFade>
			{#each tabs as t}
				<a href={t.href} aria-current={on(t.href) ? 'page' : undefined}>{t.label}{#if t.count}<span class="ct">{t.count}</span>{/if}</a>
			{/each}
			<a href="/status" class="side">Status</a>
		</nav>
	</div>
</div>

{#if level && level !== 'director'}
	<p class="lvl"><b>{LEVEL_INFO[level].label}.</b> {LEVEL_INFO[level].can} Anything else is greyed out.</p>
{/if}

<div class="adm"><TabContent {tabs}>{@render children()}</TabContent></div>

<style>
	/* Shared by every admin sub-tab. */
	:global(.adm .top) {
		display: flex;
		align-items: center;
		justify-content: space-between;
		flex-wrap: wrap;
		gap: 12px;
	}
	:global(.adm .top :is(h1, h2)) {
		margin: 0;
	}
	:global(.adm .top + .lede) {
		margin-top: 10px;
	}
	:global(.adm .top.sec) {
		margin-top: 32px;
	}
	:global(.adm .acts) {
		display: flex;
		flex-wrap: wrap;
		gap: 6px;
		margin-top: 6px;
	}
	:global(.adm .acts.end) {
		justify-content: flex-end;
		margin-top: 0;
	}
	:global(.adm .btn.sm) {
		min-height: 28px !important;
		padding: 3px 10px !important;
		font-size: 12px !important;
		white-space: nowrap;
	}
	:global(.adm .card h2) {
		margin-top: 0;
	}
	:global(.adm select) {
		width: 100%;
	}
	:global(.adm .tbl) {
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
		margin-top: 12px;
	}
	:global(.adm .tbl tr:last-child td) {
		border-bottom: 0;
	}
	:global(.adm td form) {
		margin: 0;
	}
	:global(.adm td .btn) {
		min-height: 30px;
		padding: 0 10px;
	}
	:global(.adm .revoked) {
		opacity: 0.55;
	}
	:global(.adm h2.sec) {
		margin-top: 32px;
	}
	.lvl {
		margin: 0;
		padding: 8px max(5vw, 16px);
		border-bottom: 1px solid var(--line);
		font-size: 14px;
		color: var(--ink2);
	}
	:global(.adm .btn:disabled) {
		opacity: 0.45;
		cursor: not-allowed;
	}
	.adminbar {
		border-bottom: 1px solid var(--line);
		background: var(--panel);
		padding-inline: max(5vw, 16px);
	}
	.adminbar .wrap {
		display: flex;
		align-items: center;
		gap: 20px;
	}
	.ttl {
		font: 700 13px 'Space Grotesk', sans-serif;
		text-transform: uppercase;
		letter-spacing: 0.06em;
		color: var(--ink2);
		white-space: nowrap;
	}
	nav {
		display: flex;
		gap: 2px;
		overflow-x: auto;
		scrollbar-width: none;
		flex: 1;
	}
	nav a {
		flex: none;
		display: inline-flex;
		gap: 6px;
		align-items: center;
		padding: 12px 12px 10px;
		color: var(--ink2);
		text-decoration: none;
		font-weight: 600;
		font-size: 14px;
		border-bottom: 2px solid transparent;
	}
	nav a:hover {
		color: var(--ink);
	}
	nav a[aria-current='page'] {
		color: var(--ink);
		border-bottom-color: var(--acc);
	}
	nav .side {
		margin-left: auto;
		font-weight: 500;
	}
	.ct {
		background: var(--acc);
		color: #ffffff;
		border-radius: 99px;
		font-size: 11px;
		padding: 0 6px;
		line-height: 18px;
	}
	@media (max-width: 700px) {
		.ttl {
			display: none;
		}
	}
</style>
