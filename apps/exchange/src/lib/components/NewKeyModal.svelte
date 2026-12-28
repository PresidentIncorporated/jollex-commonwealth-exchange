<script lang="ts">
	// A new API key, shown once.
	import Modal from './Modal.svelte';
	let { key = $bindable('') }: { key?: string } = $props();
	let copied = $state(false);
	async function copy() {
		await navigator.clipboard.writeText(key);
		copied = true;
	}
</script>

<Modal open={!!key} title="Copy your new key" onclose={() => { key = ''; copied = false; }}>
	<div class="b">
		<p>Copy it now and keep it on your bank's server. It won't be shown again.</p>
		<code>{key}</code>
		<button class="btn" type="button" onclick={copy}>{copied ? 'Copied ✓' : 'Copy key'}</button>
	</div>
</Modal>

<style>
	.b {
		display: grid;
		gap: 14px;
		justify-items: start;
		padding: 16px 20px 20px;
	}
	p {
		margin: 0;
	}
	code {
		width: 100%;
		word-break: break-all;
		padding: 10px 12px;
		border: 1px solid var(--line);
		border-radius: 8px;
		background: var(--panel);
		font-size: 13px;
	}
</style>
