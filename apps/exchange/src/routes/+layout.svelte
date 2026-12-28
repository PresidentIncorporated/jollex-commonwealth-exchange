<script lang="ts">
	import { dev } from '$app/environment';
	import { page } from '$app/state';
	import { bankIcon } from '$lib/bank/icon';
	import LoadingBar from '$lib/components/LoadingBar.svelte';
	import { guardReset, guardSubmit } from '$lib/formGuard';
	import Toasts from '$lib/components/Toasts.svelte';
	let { data, children } = $props();
	// Loaded only under `vite dev`; production builds drop it entirely (no JS, no CSS).
	const switcher = dev ? import('$lib/DevSwitcher.svelte') : null;
</script>

<svelte:head>
	<!-- The only icon link: a hosted bank's own icon on its pages, the JEX icon everywhere else. -->
	<link rel="icon" href={bankIcon(page.data) ?? '/favicon.svg'} />
</svelte:head>

<svelte:window onsubmit={guardSubmit} onpageshow={guardReset} />

<LoadingBar />
{@render children()}
<Toasts />
{#if switcher && data.devLogins}
	{#await switcher then m}<m.default info={data.devLogins} />{/await}
{/if}
