<script lang="ts">
	import '$lib/bank/bank.css';
	import { bankTheme } from '$lib/bank/theme';
	let { data, children } = $props();
	const t = $derived(bankTheme(data.site));
</script>

<svelte:head>
	<title>{t.theme.displayName}</title>
	{@html `<style>${t.css}</style>`}
	<meta name="robots" content="noindex" />
</svelte:head>

<div class="bank">
	{#if data.site.nation.sandbox}
		<div class="sandbox" role="note">Sandbox bank for testing. The money here isn't real.</div>
	{/if}
	{@render children()}
</div>

<style>
	:global(body:has(.bank)) {
		margin: 0;
	}
	/* Signed-in pages (customer and console) fill the window exactly; their content area scrolls. */
	.bank:has(:global(.shell)) {
		height: 100vh;
		height: 100dvh;
		min-height: 0;
		display: flex;
		flex-direction: column;
		overflow: hidden;
	}
	.sandbox {
		flex: none;
		background: #fff4ce;
		color: #3d2e00;
		font: 600 13px Inter, sans-serif;
		text-align: center;
		padding: 6px 12px;
	}
</style>
