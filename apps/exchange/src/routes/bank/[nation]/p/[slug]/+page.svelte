<script lang="ts">
	import PublicSite from '$lib/bank/PublicSite.svelte';
	import TextBlocks from '$lib/bank/TextBlocks.svelte';
	import { bankTheme } from '$lib/bank/theme';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
</script>

<svelte:head><title>{data.page.title} · {t.theme.displayName}</title></svelte:head>

<PublicSite site={data.site} base={data.base} signedIn={!!data.user}>
	<article class="page">
		<h1>{data.page.title}</h1>
		<TextBlocks text={data.page.body} />
	</article>
</PublicSite>

<style>
	.page {
		max-width: 760px;
	}
	.page :global(p),
	.page :global(li) {
		line-height: 1.65;
	}
</style>
