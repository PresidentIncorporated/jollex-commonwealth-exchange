<script lang="ts">
	import { cwu } from '$lib/format';
	import Network from '$lib/proposal/Network.svelte';
	import Words from '$lib/proposal/Words.svelte';
	import Citizens from '$lib/proposal/Citizens.svelte';
	import Offer from '$lib/proposal/Offer.svelte';
	import Roadmap from '$lib/proposal/Roadmap.svelte';
	let { data } = $props();
	const s = $derived(data.snapshot);
</script>

<svelte:head><title>Jollex Commonwealth Exchange</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>A shared bank and money exchange for micronations and their citizens</h1>
		<p class="lede">
			JEX helps micronations run their own banks, and lets their citizens hold, swap and trade each other's money. Your country
			stays in charge of its own money. Prices follow supply and demand. Strict rules mean no country can cheat the others.
		</p>
		<p style="display:flex;gap:10px;flex-wrap:wrap;margin-top:20px">
			<a class="btn" href="/join">Become a founding member</a>
			<a class="btn ghost" href="#words">How it works</a>
		</p>
	</div>
</section>

<section class="band mint" aria-label="Exchange at a glance">
	<div class="wrap">
		{#if data.dbError}<p class="error">{data.dbError}</p>{/if}
		<div class="g4">
			<div class="stat"><span>Commonwealth Units, ever</span><b>{s ? cwu(s.cwu.total_micro, 0) : '1,000,000,000'}</b></div>
			<div class="stat"><span>Still in the Reserve</span><b>{s ? cwu(s.cwu.reserve_micro, 0) : '–'}</b></div>
			<div class="stat"><span>Member countries</span><b>{s ? s.members.length : '–'}</b></div>
			<div class="stat"><span>Currencies trading</span><b>{s ? s.markets.filter((m) => m.status === 'active').length : '–'}</b></div>
		</div>
	</div>
</section>

<Network />
<Words />
<Citizens />
<Offer />
<Roadmap />

<section class="band alt">
	<div class="wrap">
		<h2>What's here</h2>
		<div class="g3">
			<a class="card" href="/markets"><h3>Markets</h3><p>Every member currency, its price in CWU and how big its jar is.</p></a>
			<a class="card" href="/members"><h3>Members</h3><p>Each member country, its report card level and every problem on its public record.</p></a>
			<a class="card" href="/reserve"><h3>Reserve</h3><p>Where all one billion Commonwealth Units are right now. The total can never change.</p></a>
			<a class="card" href="/rules"><h3>Rules</h3><p>How prices work, trading limits, how cheaters are stopped and who is in charge.</p></a>
			<a class="card" href="/join"><h3>Join</h3><p>What a country needs to join, and what happens after it's approved.</p></a>
			<a class="card" href="/theme-preview"><h3>Branding studio</h3><p>How a central bank designs its own citizens' banking app.</p></a>
		</div>
	</div>
</section>
