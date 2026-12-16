<script lang="ts">
	import type { Snippet } from 'svelte';
	import { page } from '$app/state';
	import type { BankSite } from './types';
	import { bankTheme } from './theme';
	import { rateLine, siteContent } from './site';

	// The public face of a hosted bank: what anyone sees before signing in.
	let { site, base, signedIn, children }: { site: BankSite; base: string; signedIn: boolean; children: Snippet } = $props();
	const t = $derived(bankTheme(site));
	const c = $derived(siteContent(site));
	const home = $derived(base || '/');
	const menu = $derived(c.pages.filter((p) => p.in_menu));
	const rate = $derived(c.show_rate ? rateLine(site) : null);
	const contact = $derived([c.contact.email, c.contact.phone, c.contact.address, c.contact.hours].some(Boolean));
	let open = $state(false);
</script>

<div class="site">
	<header>
		<div class="in">
			<a class="name" href={home}>
				<b>{t.theme.displayName}</b>
				{#if t.theme.tagline}<span>{t.theme.tagline}</span>{/if}
			</a>
			<button class="menu-btn" type="button" aria-expanded={open} aria-controls="site-menu" onclick={() => (open = !open)}>Menu</button>
			<nav id="site-menu" class:open aria-label="Website">
				<a href={home} aria-current={page.url.pathname === home ? 'page' : undefined}>Home</a>
				{#each menu as p}
					<a href="{base}/p/{p.slug}" aria-current={page.url.pathname === `${base}/p/${p.slug}` ? 'page' : undefined}>{p.title}</a>
				{/each}
				<span class="acts">
					{#if signedIn}
						<a class="btn small" href={home}>Your accounts</a>
					{:else}
						<a class="btn ghost small" href="{base}/signin">Sign in</a>
						{#if site.signups_open}<a class="btn small" href="{base}/signup">Open an account</a>{/if}
					{/if}
				</span>
			</nav>
		</div>
	</header>

	{#if c.notice.text}
		<div class="notice" class:warn={c.notice.tone === 'warn'} role="note"><div class="in">{c.notice.text}</div></div>
	{/if}

	<main id="main" class="in">
		{@render children()}
	</main>

	<footer>
		<div class="in cols">
			<div>
				<b>{t.theme.displayName}</b>
				<p class="muted">{site.nation.name.replace(/\s*\(.*\)$/, '')}'s central bank{#if site.currency}{' · '}{site.currency.name} ({site.currency.code}){/if}</p>
				{#if rate}<p class="muted">Today on the exchange: {rate}</p>{/if}
			</div>
			{#if contact}
				<div>
					<b>Contact</b>
					{#if c.contact.email}<p class="muted"><a href="mailto:{c.contact.email}">{c.contact.email}</a></p>{/if}
					{#if c.contact.phone}<p class="muted">{c.contact.phone}</p>{/if}
					{#if c.contact.address}<p class="muted pre">{c.contact.address}</p>{/if}
					{#if c.contact.hours}<p class="muted pre">{c.contact.hours}</p>{/if}
				</div>
			{/if}
			{#if c.pages.length}
				<div>
					<b>Pages</b>
					{#each c.pages as p}<p class="muted"><a href="{base}/p/{p.slug}">{p.title}</a></p>{/each}
				</div>
			{/if}
		</div>
		<p class="in jex muted">Hosted on the Jollex Commonwealth Exchange.</p>
	</footer>
</div>

<style>
	.site {
		min-height: 100vh;
		display: flex;
		flex-direction: column;
		background: var(--n-bg);
	}
	.in {
		max-width: 1080px;
		margin: 0 auto;
		padding: 0 20px;
		width: 100%;
	}
	header {
		position: sticky;
		top: 0;
		z-index: 5;
		background: var(--n-primary);
		color: var(--n-on-primary);
	}
	header .in {
		display: flex;
		align-items: center;
		gap: 16px;
		min-height: 64px;
		flex-wrap: wrap;
	}
	header a.name,
	header nav > a {
		color: var(--n-on-primary);
	}
	.name {
		display: flex;
		flex-direction: column;
		text-decoration: none;
		margin-right: auto;
		padding: 10px 0;
	}
	.name b {
		font-family: var(--n-font-heading);
		font-size: 19px;
	}
	.name span {
		font-size: 12.5px;
		opacity: 0.85;
	}
	nav {
		display: flex;
		align-items: center;
		gap: 4px;
		flex-wrap: wrap;
	}
	nav > a {
		text-decoration: none;
		padding: 8px 10px;
		border-radius: var(--n-radius);
		font-size: 14.5px;
	}
	nav > a:hover,
	nav > a[aria-current='page'] {
		background: color-mix(in srgb, var(--n-on-primary) 14%, transparent);
	}
	.acts {
		display: flex;
		gap: 8px;
		margin-left: 8px;
	}
	.acts .btn {
		text-decoration: none;
	}
	.acts .btn.ghost {
		color: var(--n-on-primary);
		border-color: color-mix(in srgb, var(--n-on-primary) 55%, transparent);
		background: transparent;
	}
	.acts .btn:not(.ghost) {
		background: var(--n-on-primary);
		color: var(--n-primary);
	}
	.menu-btn {
		display: none;
		background: transparent;
		color: inherit;
		border: 1px solid color-mix(in srgb, var(--n-on-primary) 55%, transparent);
		border-radius: var(--n-radius);
		padding: 6px 12px;
		font: inherit;
		cursor: pointer;
	}
	.notice {
		background: color-mix(in srgb, var(--n-accent) 14%, var(--n-surface));
		border-bottom: 1px solid color-mix(in srgb, var(--n-accent) 35%, transparent);
		padding: 10px 0;
		font-size: 14.5px;
	}
	.notice.warn,
	.notice.warn .in {
		background: #fff4ce;
		color: #3d2e00;
		border-color: #e8d48a;
	}
	main.in {
		flex: 1;
		padding-top: 32px;
		padding-bottom: 48px;
	}
	footer {
		border-top: 1px solid color-mix(in srgb, var(--n-ink) 12%, transparent);
		background: var(--n-surface);
		padding: 28px 0 18px;
	}
	.cols {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
		gap: 24px;
	}
	footer p {
		margin: 4px 0;
		font-size: 14px;
	}
	.pre {
		white-space: pre-line;
	}
	.jex {
		margin-top: 20px;
		font-size: 12.5px;
	}
	@media (max-width: 720px) {
		.menu-btn {
			display: block;
		}
		nav {
			display: none;
			width: 100%;
			flex-direction: column;
			align-items: stretch;
			padding-bottom: 12px;
		}
		nav.open {
			display: flex;
		}
		.acts {
			margin: 8px 0 0;
		}
	}
</style>
