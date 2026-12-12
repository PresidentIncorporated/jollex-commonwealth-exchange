<script lang="ts">
	import '$lib/proposal/proposal.css';
	import Network from '$lib/proposal/Network.svelte';
	import Words from '$lib/proposal/Words.svelte';
	import Citizens from '$lib/proposal/Citizens.svelte';
	import Offer from '$lib/proposal/Offer.svelte';
	import Unit from '$lib/proposal/Unit.svelte';
	import Rates from '$lib/proposal/Rates.svelte';
	import Deals from '$lib/proposal/Deals.svelte';
	import Accounts from '$lib/proposal/Accounts.svelte';
	import Safety from '$lib/proposal/Safety.svelte';
	import Reputation from '$lib/proposal/Reputation.svelte';
	import Reputation2 from '$lib/proposal/Reputation2.svelte';
	import Upgrades from '$lib/proposal/Upgrades.svelte';
	import Charge from '$lib/proposal/Charge.svelte';
	import Roadmap from '$lib/proposal/Roadmap.svelte';
	import Founding from '$lib/proposal/Founding.svelte';
	import Joining from '$lib/proposal/Joining.svelte';

	let { data } = $props();

	const chapters = [
		['how', 'How it works'],
		['unit', 'The Commonwealth Unit'],
		['prices', 'Prices and deals'],
		['accounts', 'Accounts and safety'],
		['reputation', 'Report cards'],
		['rules', 'Who is in charge'],
		['plan', 'The plan'],
		['joining', 'Joining']
	];
</script>

<svelte:head><title>Info · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>How JEX works</h1>
		<p class="lede">Everything about the exchange in one place: how money moves between countries, how prices are set, the safety rules, and how a country joins.</p>
		<nav class="chapters" aria-label="On this page">
			{#each chapters as [id, label]}<a href="#{id}">{label}</a>{/each}
		</nav>
		{#if data.hasOpenApplication}
			<p class="note">Your application is with the Membership Committee. <a href="/account">See its status</a>.</p>
		{:else}
			<p><a class="btn" href="/apply">Apply to join</a></p>
		{/if}
	</div>
</section>

<div id="how"><Network /><Words /><Citizens /><Offer /></div>
<div id="unit"><Unit /></div>
<div id="prices"><Rates /><Deals /></div>
<div id="accounts"><Accounts /><Safety /></div>
<div id="reputation"><Reputation /><Reputation2 /></div>
<div id="rules"><Charge /><Upgrades /></div>
<div id="plan"><Roadmap /></div>
<div id="joining"><Founding level={2} /><Joining /></div>

<style>
	.chapters {
		display: flex;
		flex-wrap: wrap;
		gap: 8px;
		margin: 18px 0;
	}
	.chapters a {
		padding: 6px 12px;
		border: 1px solid var(--line);
		border-radius: 999px;
		text-decoration: none;
		color: var(--ink);
		font-size: 14px;
		background: var(--panel);
	}
	.chapters a:hover {
		border-color: var(--acc);
	}
</style>
