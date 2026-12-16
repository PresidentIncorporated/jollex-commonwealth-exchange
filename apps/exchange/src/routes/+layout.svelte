<script lang="ts">
	import { dev } from '$app/environment';
	let { data, children } = $props();
	// Loaded only under `vite dev`; production builds drop it entirely (no JS, no CSS).
	const switcher = dev ? import('$lib/DevSwitcher.svelte') : null;
</script>

{@render children()}
{#if switcher && data.devLogins}
	{#await switcher then m}<m.default info={data.devLogins} />{/await}
{/if}
