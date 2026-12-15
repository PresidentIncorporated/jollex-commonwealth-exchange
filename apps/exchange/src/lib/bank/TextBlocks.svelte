<script lang="ts">
	import { blocks } from './site';
	// Text from the bank's governors is always drawn as text, never as HTML.
	let { text }: { text: string } = $props();
	const bs = $derived(blocks(text));
</script>

{#each bs as b}
	{#if b.kind === 'h'}
		<h3>{b.text}</h3>
	{:else if b.kind === 'ul'}
		<ul>{#each b.items as it}<li>{it}</li>{/each}</ul>
	{:else}
		<p>{#each b.lines as l, i}{#if i}<br />{/if}{l}{/each}</p>
	{/if}
{/each}
