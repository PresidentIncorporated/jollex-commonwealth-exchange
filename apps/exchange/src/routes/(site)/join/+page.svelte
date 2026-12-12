<script lang="ts">
	import { TIER_RULES } from '@jex/core';
	import { cwu } from '$lib/format';
	import Founding from '$lib/proposal/Founding.svelte';
	import Joining from '$lib/proposal/Joining.svelte';
</script>

<svelte:head><title>Join · JEX</title></svelte:head>

<Founding />

<section class="band">
	<div class="wrap g2">
		<div>
			<h2>What a country needs</h2>
			<ul>
				<li>A real website and a working government</li>
				<li>Citizens, and at least 3 to 6 months of history</li>
				<li>An existing member who vouches for it</li>
				<li>A law at home protecting JEX's account at its central bank</li>
			</ul>
			<p>No deposit is needed. New countries start as Members with a trading limit of {cwu(TIER_RULES.member.tradingLimit, 0)} CWU.</p>
		</div>
		<div>
			<h2>How to apply</h2>
			<p>Create a JEX login, then fill in the application. The Membership Committee reviews it, and you can follow its status on your account page.</p>
			<p><a class="btn" href="/apply">Apply to join</a></p>
		</div>
	</div>
</section>

<Joining />
