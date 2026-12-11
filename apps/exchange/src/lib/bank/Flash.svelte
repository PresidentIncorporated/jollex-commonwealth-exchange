<script lang="ts">
	let { form }: { form: { message?: string; error?: string } | null | undefined } = $props();
</script>

{#if form?.error}<p class="alert" role="alert">{form.error}</p>{/if}
{#if form?.message}<p class="alert ok" role="status">{form.message}</p>{/if}
