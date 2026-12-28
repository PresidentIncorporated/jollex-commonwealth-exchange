<script lang="ts">
	// A form in a pop-up. Errors show inside it and keep what was typed; when it works the pop-up closes,
	// the page's data reloads and the action's `ok`/`message` text shows as a toast.
	import { invalidateAll } from '$app/navigation';
	import { applyAction, enhance } from '$app/forms';
	import type { Snippet } from 'svelte';
	import { toast } from '$lib/toast.svelte';
	import Modal from './Modal.svelte';

	let {
		open = $bindable(false),
		title,
		action,
		submit,
		busyLabel = 'Saving…',
		danger = false,
		disabled = false,
		wide = false,
		enctype,
		onclose,
		onsuccess,
		children
	}: {
		open?: boolean;
		title: string;
		action: string;
		/** Text of the main button. */
		submit: string;
		busyLabel?: string;
		danger?: boolean;
		disabled?: boolean;
		wide?: boolean;
		enctype?: 'multipart/form-data';
		onclose?: () => void;
		/** Gets what the action returned. Return true to skip the toast. */
		onsuccess?: (data: Record<string, unknown>) => boolean | void;
		children?: Snippet;
	} = $props();
	let busy = $state(false);
	let error = $state('');

	function close() {
		error = '';
		open = false;
		onclose?.();
	}
</script>

<Modal {open} {title} {wide} locked={busy} onclose={close}>
	<form
		method="POST"
		{action}
		{enctype}
		class="fm"
		use:enhance={({ cancel }) => {
			if (busy) return cancel();
			busy = true;
			error = '';
			return async ({ result }) => {
				try {
					if (result.type === 'success') {
						const d = (result.data ?? {}) as Record<string, unknown>;
						await invalidateAll();
						const quiet = onsuccess?.(d);
						const text = d.ok ?? d.message;
						if (!quiet && typeof text === 'string') toast(text, d.passed !== false);
						close();
					} else if (result.type === 'failure') {
						error = String(result.data?.error ?? 'That didn\'t work. Try again.');
					} else if (result.type === 'error') {
						error = result.error?.message || 'That didn\'t work. Try again.';
					} else {
						await applyAction(result);
						close();
					}
				} finally {
					busy = false;
				}
			};
		}}
	>
		<div class="form body">{@render children?.()}</div>
		{#if error}<p class="err" role="alert">{error}</p>{/if}
		<footer>
			<button type="button" class="btn ghost" disabled={busy} onclick={close}>Cancel</button>
			<button class="btn" class:danger disabled={disabled || busy}>{busy ? busyLabel : submit}</button>
		</footer>
	</form>
</Modal>

<style>
	.fm {
		display: flex;
		flex-direction: column;
		min-height: 0;
		margin: 0;
	}
	.body {
		display: grid;
		padding: 16px 20px 20px;
		overflow-y: auto;
		align-content: start;
		gap: 14px;
	}
	.body :global(p) {
		margin: 0;
		font-size: 14px;
		line-height: 1.5;
	}
	.body :global(label) {
		display: grid;
		align-content: start;
		gap: 5px;
		margin: 0;
		font-size: 14px;
		font-weight: 600;
	}
	.body :global(.hint) {
		font-size: 13px;
		font-weight: 400;
		color: var(--ink2, var(--muted));
	}
	.body :global(.two) {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(min(100%, 230px), 1fr));
		gap: 14px;
	}
	.body :global(label.check) {
		display: flex;
		align-items: center;
		gap: 8px;
		font-weight: 500;
	}
	.body :global(label.check input) {
		flex: none;
		width: auto;
		min-height: 0;
	}
	.err {
		flex: none;
		max-width: none !important;
		margin: 0 20px 14px !important;
		padding: 10px 14px;
		border: 1px solid #b42318;
		border-radius: 10px;
		background: color-mix(in srgb, #b42318 6%, transparent);
		color: #b42318;
		font-size: 14px;
	}
	footer {
		flex: none;
		display: flex;
		justify-content: flex-end;
		flex-wrap: wrap;
		gap: 10px;
		padding: 14px 20px;
		border-top: 1px solid var(--line);
	}
	footer .danger {
		background: #b42318 !important;
		border-color: #b42318 !important;
		color: #fff !important;
	}
</style>
