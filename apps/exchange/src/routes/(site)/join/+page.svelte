<script lang="ts">
	import { TIER_RULES } from '@jex/core';
	import { cwu } from '$lib/format';
</script>

<svelte:head><title>Join · JEX</title></svelte:head>

<section class="band mint">
	<div class="wrap g2">
		<div>
			<h1>Be a founding member</h1>
			<p class="lede">We are looking for a small group of founding countries. Founders help write the Charter, and run the Governing Council and the Membership Committee until a new Charter is adopted.</p>
		</div>
		<div>
			<h2>To join, tell us</h2>
			<ul>
				<li>Your country's name and currency</li>
				<li>Hosted (use our software) or connected (plug in your own)</li>
				<li>About how many citizens would use it</li>
				<li>Which rules in the proposal you would change</li>
			</ul>
			<p>Reply to the JEX representative who sent you the <a href="/proposal.html" style="color:inherit">proposal</a>.</p>
		</div>
	</div>
</section>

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
			<p>No deposit is needed. New countries start at Probation with a trading limit of {cwu(TIER_RULES.probation.tradingLimit, 0)} CWU.</p>
		</div>
		<div>
			<h2>After approval</h2>
			<ol class="steps">
				<li><div><b>Set up the bank</b>Hosted or connected. Your central bank opens one account for JEX, holding only your money.</div></li>
				<li><div><b>Agree a starting price</b>You and the Membership Committee agree what your money is worth in CWU.</div></li>
				<li><div><b>Fill the jar</b>Your central bank puts in your money; the Reserve adds the starting CWU, which is locked.</div></li>
				<li><div><b>Trade</b>Citizens everywhere can swap into and out of your money, up to your trading limit.</div></li>
				<li><div><b>Grow</b>A good record moves you up: Member after 3 months, Trusted after 12.</div></li>
			</ol>
		</div>
	</div>
</section>
