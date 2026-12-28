<script lang="ts">
	import { dismiss, toasts } from '$lib/toast.svelte';
</script>

<div class="toasts" role="status" aria-live="polite">
	{#each toasts as t (t.id)}
		<div class="toast" class:bad={!t.good}>
			<span class="i" aria-hidden="true">{t.good ? '✓' : '!'}</span>
			<span class="t">{t.text}</span>
			<button type="button" onclick={() => dismiss(t.id)} aria-label="Dismiss">×</button>
		</div>
	{/each}
</div>

<style>
	.toasts {
		position: fixed;
		z-index: 60;
		left: 50%;
		bottom: 24px;
		transform: translateX(-50%);
		width: min(480px, calc(100vw - 32px));
		display: grid;
		gap: 8px;
		pointer-events: none;
	}
	.toast {
		pointer-events: auto;
		display: flex;
		align-items: flex-start;
		gap: 10px;
		padding: 12px 14px;
		border-radius: 12px;
		background: #0b0c0c;
		color: #fff;
		font: 500 14px/1.45 Inter, system-ui, sans-serif;
		box-shadow: 0 8px 28px rgb(0 0 0 / 0.25);
	}
	.i {
		flex: none;
		width: 20px;
		height: 20px;
		border-radius: 50%;
		display: grid;
		place-items: center;
		background: #0a7a45;
		font-size: 12px;
		font-weight: 700;
	}
	.bad .i {
		background: #d92d3a;
	}
	.t {
		flex: 1;
		min-width: 0;
		overflow-wrap: anywhere;
	}
	button {
		flex: none;
		border: 0;
		padding: 0 4px;
		background: none;
		color: inherit;
		font: 20px/1 Inter, sans-serif;
		cursor: pointer;
	}
</style>
