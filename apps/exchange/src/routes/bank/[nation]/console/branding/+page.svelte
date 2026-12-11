<script lang="ts">
	import ThemeStudio from '$lib/components/ThemeStudio.svelte';
	import { bankTheme } from '$lib/bank/theme';
	let { data, form: rawForm } = $props();
	const form = $derived(rawForm as { message?: string; error?: string } | null);
	const t = $derived(bankTheme(data.site));
</script>

<svelte:head><title>Branding · Console</title></svelte:head>

<h1>Branding</h1>
<p>One design for both your citizens' bank and this console. Safety screens (payment confirmations, warnings, fees, trust badges) always look the same.</p>
{#if form?.error}<p class="alert" role="alert">{form.error}</p>{/if}
<div class="studio-wrap">
	<ThemeStudio
		initial={t.theme}
		publishAction={data.overview.role === 'governor' ? '?/publish' : undefined}
		message={form?.message ?? (data.overview.role !== 'governor' ? 'Only governors can publish.' : null)}
	/>
</div>

<style>
	.studio-wrap {
		border: 1px solid var(--line);
		border-radius: var(--n-radius);
		overflow: hidden;
	}
</style>
