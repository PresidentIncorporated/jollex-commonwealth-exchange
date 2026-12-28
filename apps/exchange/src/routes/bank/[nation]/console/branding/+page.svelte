<script lang="ts">
	import ThemeStudio from '$lib/components/ThemeStudio.svelte';
	import FormModal from '$lib/components/FormModal.svelte';
	import { bankIcon } from '$lib/bank/icon';
	import { bankTheme } from '$lib/bank/theme';
	let { data, form: rawForm } = $props();
	const form = $derived(rawForm as { message?: string; error?: string } | null);
	const t = $derived(bankTheme(data.site));
	const gov = $derived(data.overview.role === 'governor');
	const icon = $derived(bankIcon(data));
	let modal = $state<'' | 'icon' | 'unicon'>('');
	const close = () => (modal = '');
</script>

<svelte:head><title>Branding · Console</title></svelte:head>

<h1>Branding</h1>
<p>One design for both your citizens' bank and this console. Safety screens (payment confirmations, warnings, fees, trust badges) always look the same.</p>
{#if form?.error}<p class="alert" role="alert">{form.error}</p>{/if}
<div class="favicon">
	<img src={icon ?? '/favicon.svg'} alt="" width="32" height="32" />
	<div>
		<b>Favicon</b>
		<span class="muted">The small picture on the browser tab. {icon ? 'This is your own.' : 'Your bank shows the JEX one until you add yours.'}</span>
	</div>
	{#if gov}
		<div class="row">
			<button type="button" class="btn small ghost" onclick={() => (modal = 'icon')}>{icon ? 'Replace favicon' : 'Upload favicon'}</button>
			{#if icon}<button type="button" class="btn small ghost" onclick={() => (modal = 'unicon')}>Remove</button>{/if}
		</div>
	{/if}
</div>
<div class="studio-wrap">
	<ThemeStudio
		initial={t.theme}
		publishAction={gov ? '?/publish' : undefined}
		message={form?.message ?? (!gov ? 'Only governors can publish.' : null)}
	/>
</div>

<FormModal open={modal === 'icon'} onclose={close} title="Your bank's favicon" action="?/setIcon" enctype="multipart/form-data" submit="Upload" busyLabel="Uploading…">
	<label>Picture <input name="icon" type="file" accept="image/png,image/x-icon,image/vnd.microsoft.icon,.ico,image/jpeg,image/webp,image/gif" required /><span class="hint">A square PNG or ICO works best (also JPEG, WebP or GIF), 256 KB at most. It shows as soon as you upload it.</span></label>
</FormModal>

<FormModal open={modal === 'unicon'} onclose={close} title="Remove the favicon?" action="?/removeIcon" submit="Remove" danger>
	<p>Your bank's browser tabs will show the JEX icon again.</p>
</FormModal>

<style>
	.favicon {
		display: flex;
		flex-wrap: wrap;
		align-items: center;
		gap: 12px;
		margin: 0 0 16px;
	}
	.favicon img {
		flex: none;
		object-fit: contain;
	}
	.favicon > div:first-of-type {
		flex: 1 1 220px;
		display: grid;
	}
	.studio-wrap {
		border: 1px solid var(--line);
		border-radius: var(--n-radius);
		overflow: hidden;
	}
</style>
