<script lang="ts">
	import type { BankSite } from './types';
	import { bankTheme } from './theme';
	import { siteContent } from './site';
	import TextBlocks from './TextBlocks.svelte';

	let { site, base }: { site: BankSite; base: string } = $props();
	const t = $derived(bankTheme(site));
	const c = $derived(siteContent(site));
	const country = $derived(site.nation.name.replace(/\s*\(.*\)$/, ''));
</script>

<section class="hero">
	<h1>{c.hero.title || t.theme.displayName}</h1>
	<p class="lede">{c.hero.text || `${country}'s central bank. Open an account online and send money to anyone at the bank.`}</p>
	<p class="row">
		{#if site.signups_open}<a class="btn" href="{base}/signup">Open an account</a>{/if}
		<a class="btn ghost" href="{base}/signin">Sign in</a>
	</p>
	{#if !site.signups_open}<p class="muted">The bank isn't taking new customers online right now.</p>{/if}
</section>

{#if c.sections.length}
	<div class="sections">
		{#each c.sections as s}
			<section class="panel">
				<h2>{s.title}</h2>
				<TextBlocks text={s.body} />
			</section>
		{/each}
	</div>
{/if}

<style>
	.hero {
		padding: 24px 0 36px;
		max-width: 720px;
	}
	.hero h1 {
		font-size: clamp(30px, 4.5vw, 44px);
		line-height: 1.1;
		margin: 0 0 14px;
	}
	.lede {
		font-size: 18px;
		line-height: 1.55;
		white-space: pre-line;
	}
	.row {
		margin-top: 22px;
	}
	.row .btn {
		text-decoration: none;
	}
	.sections {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
		gap: var(--gap, 16px);
	}
	.sections h2 {
		margin-top: 0;
	}
</style>
