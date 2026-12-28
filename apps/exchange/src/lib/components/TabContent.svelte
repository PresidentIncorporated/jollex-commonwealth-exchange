<script lang="ts">
	// The page under a row of tabs. When a tab is clicked the old page steps aside at once for the new
	// tab's title and "Loading…". The old page is hidden, not removed, so a cancelled click brings it back.
	import type { Snippet } from 'svelte';
	import { openingTab } from '$lib/tabs.svelte';
	let { tabs, children }: { tabs: { href: string; label: string }[]; children: Snippet } = $props();
	const opening = $derived(openingTab(tabs));
</script>

{#if opening}
	<!-- The same frame the pages use, so the title doesn't move when the page arrives. -->
	<div class="opening band" role="status">
		<div class="wrap">
			<h1>{opening.label}</h1>
			<p>Loading…</p>
		</div>
	</div>
{/if}
<div class="tabpage" class:away={!!opening}>{@render children()}</div>

<style>
	.tabpage {
		display: contents;
	}
	.tabpage.away {
		display: none;
	}
	.opening {
		/* Not at once: a page that is quick shouldn't flicker. */
		animation: opening 0s 0.12s both;
	}
	.opening h1 {
		margin: 0;
	}
	@keyframes opening {
		from { visibility: hidden; }
		to { visibility: visible; }
	}
</style>
