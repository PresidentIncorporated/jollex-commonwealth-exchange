<script lang="ts">
	// Pop-up window. Used on the JEX site and in hosted banks: colours come from whichever theme it sits in.
	// The contents exist only while it's open, so fields start fresh every time.
	import type { Snippet } from 'svelte';
	let {
		open = $bindable(false),
		title,
		wide = false,
		locked = false,
		onclose,
		children
	}: {
		open?: boolean;
		title: string;
		wide?: boolean;
		/** Can't be closed right now (something is being saved). */
		locked?: boolean;
		onclose?: () => void;
		children: Snippet;
	} = $props();
	const uid = $props.id();
	let dialog = $state<HTMLDialogElement>();
	$effect(() => {
		if (open && dialog && !dialog.open) dialog.showModal();
	});
	function closed() {
		open = false;
		onclose?.();
	}
</script>

{#if open}
	<dialog bind:this={dialog} class:wide aria-labelledby={uid} oncancel={(e) => { if (locked && e.target === dialog) e.preventDefault(); }} onclose={closed}>
		<header>
			<h2 id={uid}>{title}</h2>
			<button class="x" type="button" disabled={locked} onclick={() => dialog?.close()} aria-label="Close">×</button>
		</header>
		{@render children()}
	</dialog>
{/if}

<style>
	dialog {
		width: min(520px, calc(100vw - 24px));
		max-width: none;
		max-height: calc(100dvh - 32px);
		padding: 0;
		border: 1px solid var(--line);
		border-radius: 16px;
		background: var(--n-bg, var(--bg));
		color: var(--n-ink, var(--ink));
		font-size: 15px !important;
		text-align: left;
		overflow: hidden;
		box-shadow: 0 24px 64px rgb(0 0 0 / 0.28);
	}
	dialog.wide {
		width: min(680px, calc(100vw - 24px));
	}
	dialog[open] {
		display: flex;
		flex-direction: column;
	}
	dialog::backdrop {
		background: rgb(10 20 15 / 0.45);
	}
	header {
		flex: none;
		display: flex;
		align-items: center;
		justify-content: space-between;
		gap: 12px;
		padding: 14px 12px 14px 20px;
		border-bottom: 1px solid var(--line);
	}
	header h2 {
		margin: 0 !important;
		font-size: 19px;
		overflow-wrap: anywhere;
	}
	.x {
		flex: none;
		width: 38px;
		height: 38px;
		border: 0;
		border-radius: 10px;
		background: transparent;
		color: inherit;
		font-size: 26px;
		line-height: 1;
		cursor: pointer;
	}
	.x:hover {
		background: color-mix(in srgb, currentColor 8%, transparent);
	}
</style>
