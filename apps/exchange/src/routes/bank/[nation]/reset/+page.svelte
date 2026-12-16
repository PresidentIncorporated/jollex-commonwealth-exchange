<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
</script>

<svelte:head><title>Choose a new password · {t.theme.displayName}</title></svelte:head>

<div class="auth">
	<div class="panel plain">
		<h1>Choose a new password</h1>
		<p class="muted">For {data.email}.</p>
		{#if form?.error}<p class="alert" role="alert">{form.error}</p>{/if}
		<form method="POST">
			<input type="email" name="username" autocomplete="username" value={data.email} hidden readonly />
			<label for="password">New password (at least 10 characters)</label>
			<input id="password" name="password" type="password" autocomplete="new-password" minlength="10" required />
			<label for="password2">New password again</label>
			<input id="password2" name="password2" type="password" autocomplete="new-password" minlength="10" required />
			<p style="margin-top:16px"><button class="btn">Save password</button></p>
		</form>
	</div>
</div>

<style>
	.auth {
		max-width: 440px;
		margin: 0 auto;
		padding: 10vh 16px 40px;
	}
</style>
