<script lang="ts">
	import { TIERS, TIER_RULES } from '@jex/core';
	import { cwu } from '$lib/format';
</script>

<svelte:head><title>Rules · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>How it works</h1>
		<p class="lede">The short version of the rules. Every rule is still a proposal: founding members help decide the final Charter.</p>
		<p><a class="btn ghost" href="/proposal.html">Read the full proposal</a></p>
	</div>
</section>

<section class="band alt">
	<div class="wrap g3">
		<div class="card">
			<h3>One shared middle unit</h3>
			<p>Swaps go through the Commonwealth Unit: A-coins → CWU → B-coins. Only 1,000,000,000 CWU will ever exist, and citizens never hold them.</p>
		</div>
		<div class="card">
			<h3>Prices follow supply and demand</h3>
			<p>Each currency has one jar holding its money and some CWU. The two piles multiplied together stay the same (x × y = k). Swaps cost 0.3%, deals 0.1%.</p>
		</div>
		<div class="card">
			<h3>No deposit to join</h3>
			<p>New countries start with a small trading limit instead. Fees pay into an insurance fund that pays back anyone hurt by a cheater.</p>
		</div>
	</div>
</section>

<section class="band">
	<div class="wrap g2">
		<div>
			<h2>Trading limits by level</h2>
			<p>The most CWU buyers can put into a country's jar. When a jar reaches its limit, buying pauses until the country moves up. A country may leave an optional bond to move up sooner.</p>
			<div class="scroll">
				<table>
					<thead><tr><th>Level</th><th>How you get there</th><th class="n">Trading limit</th><th class="n">Daily outflow</th></tr></thead>
					<tbody>
						{#each TIERS as t}
							<tr>
								<td><b>{TIER_RULES[t].label}</b></td>
								<td>{TIER_RULES[t].requirement}</td>
								<td class="n">{t === 'suspended' ? 'Buying paused' : cwu(TIER_RULES[t].tradingLimit, 0) + ' CWU'}</td>
								<td class="n">{t === 'suspended' ? 'Paused' : TIER_RULES[t].dailyOutflowBps / 100 + '%'}</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		</div>
		<div>
			<h2>Stopping cheaters</h2>
			<ul>
				<li><b>Printing money and dumping it gets nothing.</b> The starting CWU in a jar can never leave; sellers only get CWU real buyers put in.</li>
				<li><b>Seizing JEX's account</b> gets a country only its own money. It is flagged and suspended at once.</li>
				<li><b>Pumping the price</b> trips a brake: a jump of more than 20% in a day pauses buying.</li>
				<li><b>Every country checks in every few minutes.</b> JEX matches each bank's balance against its own books and publishes proof daily.</li>
			</ul>
		</div>
	</div>
</section>

<section class="band alt">
	<div class="wrap">
		<h2>Who is in charge</h2>
		<p>JEX is a private company registered in Jollaria. The member countries make the rules; the JEX company runs the computers and follows them.</p>
		<div class="g3">
			<div class="card"><h3>General Assembly</h3><p>Every member country, one central bank each. A place to talk and give advice; it doesn't vote on matters for now.</p></div>
			<div class="card"><h3>Governing Council</h3><p>Makes the decisions: limits, fees, new members, Charter changes and removing members (2 in 3 for the last two). Seats are held by the founding members.</p></div>
			<div class="card"><h3>Membership Committee</h3><p>Checks new members, sets trading limits and handles problems. Its members are appointed by the Governing Council.</p></div>
		</div>
		<h3 style="margin-top:28px">Three levels of Arbitration</h3>
		<div class="g3">
			<div class="card"><h3>Common</h3><p>One judge or exchange official. Rules on flags, brakes and suspensions within 72 hours.</p></div>
			<div class="card"><h3>Appellate</h3><p>Three judges from uninvolved countries. Hears appeals and complaints between countries.</p></div>
			<div class="card"><h3>Apex</h3><p>Members of the Governing Council. The last step; its ruling is final and public.</p></div>
		</div>
		<p class="note" style="margin-top:12px">Any country or person with a conflict of interest is barred from taking part in that case, Jollaria included.</p>
	</div>
</section>
