<script lang="ts">
	import '$lib/proposal/proposal.css';
	import { TIER_RULES } from '@jex/core';
	import { cwu } from '$lib/format';
	import type { Component } from 'svelte';
	import { tick } from 'svelte';
	import ApiDocs from '$lib/components/ApiDocs.svelte';
	import ThemeStudio from '$lib/components/ThemeStudio.svelte';
	import Design from '$lib/proposal/Design.svelte';
	import Joining from '$lib/proposal/Joining.svelte';
	import Charge from '$lib/proposal/Charge.svelte';
	import Safety from '$lib/proposal/Safety.svelte';
	import Accounts from '$lib/proposal/Accounts.svelte';
	import Upgrades from '$lib/proposal/Upgrades.svelte';
	import Reputation from '$lib/proposal/Reputation.svelte';
	import Reputation2 from '$lib/proposal/Reputation2.svelte';
	import Unit from '$lib/proposal/Unit.svelte';
	import Words from '$lib/proposal/Words.svelte';

	let { data } = $props();

	// A resource either opens a page inside the signed-in area (href) or shows its info here (modal).
	type Item = { id: string; title: string; text: string; tag?: string; href?: string };
	const groups: { title: string; items: Item[] }[] = $derived([
		{
			title: 'Membership',
			items: [
				data.hasOpenApplication
					? { id: 'app', href: '/account', title: 'Your application', text: 'See where it is and any note from the Membership Committee.', tag: 'In review' }
					: { id: 'app', href: '/apply', title: 'Apply to join', text: "Apply for your country to join JEX. It takes about 10 minutes." },
				{ id: 'needs', title: 'What a country needs', text: 'Requirements, and what happens step by step once a country is approved.' },
				{ id: 'rules', title: 'Rules', text: "Who is in charge, the safety rules, and how JEX's accounts work." }
			]
		},
		{
			title: 'For central banks',
			items: [
				{ id: 'api', title: 'API documentation', text: 'Connect your central bank: rates, quotes, your profile and balance statements.' },
				{ id: 'brand', title: 'Branding studio', text: "Design how your country's hosted bank looks: colours, fonts and wording." },
				{ id: 'tech', title: 'Your own technology', text: 'Use any system you like and never be forced to upgrade.' }
			]
		},
		{
			title: 'The exchange',
			items: [
				{ id: 'rates', href: '/exchange', title: 'Exchange rates', text: 'Every jar, its price in CWU, and what each currency buys in the others.' },
				{ id: 'cwu', title: 'The Commonwealth Unit', text: 'The middle unit every swap goes through, and why it is not money for spending.' },
				{ id: 'cards', title: 'Report cards', text: 'How each country is scored, and what happens after a complaint.' },
				{ id: 'words', title: 'Words to know', text: 'Short explanations of the words used across JEX.' }
			]
		}
	]);

	const BODIES: Record<string, Component[]> = {
		rules: [Charge, Safety, Accounts],
		tech: [Upgrades],
		cwu: [Unit],
		cards: [Reputation, Reputation2],
		words: [Words],
		brand: [Design, ThemeStudio]
	};

	let dialog: HTMLDialogElement;
	let open = $state<Item | null>(null);
	async function show(it: Item) {
		open = it;
		await tick();
		dialog.showModal();
		dialog.querySelector('.body')?.scrollTo(0, 0);
	}
	function close() {
		dialog.close();
	}
</script>

<svelte:head><title>Resources · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Resources</h1>
		<p class="lede">Everything you need in one place.</p>
		{#each groups as g}
			<h2>{g.title}</h2>
			<div class="grid">
				{#each g.items as it}
					{#if it.href}
						<a class="res" href={it.href}>
							<span class="t">{it.title}</span>
							<span class="d">{it.text}</span>
							<span class="go">{#if it.tag}<span class="pill">{it.tag}</span>{:else}Open →{/if}</span>
						</a>
					{:else}
						<button class="res" type="button" onclick={() => show(it)} aria-haspopup="dialog">
							<span class="t">{it.title}</span>
							<span class="d">{it.text}</span>
							<span class="go">Read →</span>
						</button>
					{/if}
				{/each}
			</div>
		{/each}
	</div>
</section>

<dialog
	bind:this={dialog}
	aria-labelledby="res-title"
	onclose={() => (open = null)}
	onclick={(e) => {
		if (e.target === dialog) close();
	}}
>
	{#if open}
		<header>
			<h2 id="res-title">{open.title}</h2>
			<button class="x" type="button" onclick={close} aria-label="Close">×</button>
		</header>
		<div class="body">
			{#if open.id === 'needs'}
				<div class="pad">
					<ul>
						<li>A real website and a working government</li>
						<li>Citizens, and at least 3 to 6 months of history</li>
						<li>An existing member who vouches for it</li>
						<li>A law at home protecting JEX's account at its central bank</li>
					</ul>
					<p>No deposit is needed. New countries start as Members with a trading limit of {cwu(TIER_RULES.member.tradingLimit, 0)} CWU.</p>
					{#if !data.hasOpenApplication}<p><a class="btn" href="/apply">Apply to join</a></p>{/if}
				</div>
				<Joining />
			{:else if open.id === 'api'}
				<div class="pad"><ApiDocs toc={false} /></div>
			{:else}
				{#each BODIES[open.id] ?? [] as Body}<Body />{/each}
			{/if}
		</div>
	{/if}
</dialog>

<style>
	h2 {
		margin-top: 28px;
	}
	.grid {
		display: grid;
		grid-template-columns: repeat(auto-fill, minmax(min(100%, 260px), 1fr));
		grid-auto-rows: 1fr;
		gap: 12px;
	}
	.res {
		display: flex;
		flex-direction: column;
		gap: 6px;
		min-height: 148px;
		padding: 16px 18px;
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 14px;
		color: var(--ink);
		text-decoration: none;
		text-align: left;
		font: inherit;
		cursor: pointer;
		width: 100%;
	}
	.res:hover,
	.res:focus-visible {
		border-color: var(--acc);
	}
	.t {
		font-weight: 700;
		font-size: 16px;
		line-height: 1.3;
	}
	.d {
		color: var(--ink2);
		font-size: 14.5px;
		line-height: 1.45;
		display: -webkit-box;
		-webkit-line-clamp: 3;
		line-clamp: 3;
		-webkit-box-orient: vertical;
		overflow: hidden;
	}
	.go {
		margin-top: auto;
		color: var(--acc);
		font-weight: 600;
		font-size: 14px;
	}

	dialog {
		width: min(1200px, calc(100vw - 32px));
		height: calc(100dvh - 48px);
		max-width: none;
		max-height: none;
		padding: 0;
		border: 1px solid var(--line);
		border-radius: 16px;
		background: var(--bg);
		color: var(--ink);
		overflow: hidden;
	}
	dialog[open] {
		display: flex;
		flex-direction: column;
	}
	dialog::backdrop {
		background: rgb(10 20 15 / 0.45);
	}
	header {
		display: flex;
		align-items: center;
		justify-content: space-between;
		gap: 12px;
		padding: 14px 20px;
		border-bottom: 1px solid var(--line);
		background: var(--panel);
	}
	header h2 {
		margin: 0;
		font-size: 20px;
	}
	.x {
		font-size: 26px;
		line-height: 1;
		width: 40px;
		height: 40px;
		border: 0;
		border-radius: 10px;
		background: transparent;
		color: var(--ink);
		cursor: pointer;
	}
	.x:hover {
		background: var(--line);
	}
	.body {
		flex: 1;
		overflow-y: auto;
		overflow-x: hidden;
		overscroll-behavior: contain;
	}
	.pad {
		padding: 28px clamp(16px, 3vw, 40px) 4px;
	}
	/* The info sections are full-width page bands; fit them to the pop-up. */
	.body :global(.band) {
		padding: 32px clamp(16px, 3vw, 40px);
	}
	.body :global(.wrap) {
		max-width: none;
		padding: 0;
		margin: 0;
	}
	.body :global(.band > .wrap > h2:first-child) {
		margin-top: 0;
	}
</style>
