<script lang="ts">
	import Accounts from '$lib/proposal/Accounts.svelte';
	import Safety from '$lib/proposal/Safety.svelte';
	import Upgrades from '$lib/proposal/Upgrades.svelte';
	import Charge from '$lib/proposal/Charge.svelte';
</script>

<svelte:head><title>Rules · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>How it works</h1>
		<p class="lede">Where money is kept, how cheating is stopped, how countries connect, and who is in charge. Every rule is still a proposal: the founding members help decide the final Charter.</p>
		<p class="note">Prices and deals are explained on <a href="/markets">Markets</a>, the Commonwealth Unit on <a href="/reserve">Reserve</a>, report cards on <a href="/members">Members</a>, and joining on <a href="/join">Join</a>.</p>
	</div>
</section>

<Accounts />
<Safety />
<Upgrades />
<Charge />
