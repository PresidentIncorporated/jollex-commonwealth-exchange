<script lang="ts">
	// The thin bar at the top of the window while the next page loads. Shown on every page by the root layout.
	import { navigating } from '$app/state';
</script>

{#if navigating.to}<div class="loadbar" aria-hidden="true"></div>{/if}

<style>
	.loadbar {
		position: fixed;
		inset: 0 0 auto;
		height: 3px;
		z-index: 100;
		background: var(--acc, var(--accent, #0a7a45));
		transform-origin: left;
		/* Quick pages finish before it appears, so it doesn't flicker. */
		animation: loadbar 4s cubic-bezier(0.1, 0.7, 0.2, 1) 0.1s both;
	}
	@keyframes loadbar {
		from { transform: scaleX(0); }
		to { transform: scaleX(0.95); }
	}
</style>
