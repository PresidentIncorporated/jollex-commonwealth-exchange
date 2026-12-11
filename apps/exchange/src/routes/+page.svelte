<script lang="ts">
	import { CWU_TOTAL_SUPPLY, CWU_SCALE } from '@jex/core';
	const supply = (CWU_TOTAL_SUPPLY / CWU_SCALE).toLocaleString('en-US');
</script>

<svelte:head><title>Jollex Commonwealth Exchange</title></svelte:head>

<main>
	<p class="note">Early build. Nothing here moves real money yet.</p>
	<h1>Jollex Commonwealth Exchange</h1>
	<p class="lede">Shared banking and currency exchange for micronations and their citizens.</p>
	<p><b>{supply}</b> Commonwealth Units exist, and that number will never change.</p>
	<ul>
		<li><a href="/theme-preview">Branding studio</a>: how a central bank designs its own banking app</li>
	</ul>
</main>

<style>
	main {
		max-width: 760px;
		margin: 0 auto;
		padding: 48px 20px;
		font: 17px/1.6 Inter, system-ui, sans-serif;
	}
	h1 {
		font: 700 clamp(32px, 5vw, 48px)/1.1 'Space Grotesk', sans-serif;
		letter-spacing: -0.02em;
		margin: 0 0 12px;
	}
	.lede {
		font-size: 20px;
	}
	.note {
		font-size: 14px;
		color: #4a504d;
	}
	a {
		color: #0a7a45;
	}
</style>
