<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
</script>

<svelte:head><title>Reset your password · {t.theme.displayName}</title></svelte:head>

<div class="auth">
	<div class="panel plain">
		<h1>Reset your password</h1>
		{#if form?.sent}
			<p class="alert ok" role="status">If {form.sent} has a login here, we've sent it a link. Open it in this browser within an hour to choose a new password.</p>
			<p class="muted">No email? Check your spam folder, or <a href="{data.base}/forgot">try again</a>.</p>
		{:else}
			<p class="muted">Enter the email you sign in with and we'll send you a link to choose a new password.</p>
			{#if form?.error}<p class="alert" role="alert">{form.error}</p>{/if}
			<form method="POST">
				<label for="email">Email</label>
				<input id="email" name="email" type="email" autocomplete="username" required value={form?.email ?? ''} />
				<p style="margin-top:16px"><button class="btn">Send link</button></p>
			</form>
		{/if}
		<p class="muted"><a href="{data.base}/signin">← Back to sign in</a></p>
	</div>
</div>

<style>
	.auth {
		max-width: 440px;
		margin: 0 auto;
		padding: 10vh 16px 40px;
	}
</style>
