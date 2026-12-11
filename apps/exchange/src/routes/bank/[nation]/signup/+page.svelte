<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const country = $derived(data.site.nation.name.replace(/\s*\(.*\)$/, ''));
</script>

<div class="auth">
	<div class="panel plain">
		<h1>Open an account</h1>
		<p class="muted">
			Step 1 of 2: create a login for {t.theme.displayName}. Next you'll give your details, and {country}'s central bank
			checks them before your account opens.
		</p>
		{#if form?.sent}
			<p class="alert ok" role="status">We sent a link to <b>{form.email}</b>. Open it to confirm your email, then sign in.</p>
		{:else}
			{#if !data.site.signups_open}<p class="alert">This bank isn't taking new customers right now.</p>{/if}
			{#if form?.error}<p class="alert" role="alert">{form.error}</p>{/if}
			<form method="POST">
				<label for="email">Email</label>
				<input id="email" name="email" type="email" autocomplete="email" required value={form?.email ?? ''} />
				<label for="password">Password (at least 10 characters)</label>
				<input id="password" name="password" type="password" autocomplete="new-password" minlength="10" required />
				<label for="password2">Password again</label>
				<input id="password2" name="password2" type="password" autocomplete="new-password" minlength="10" required />
				<p style="margin-top:16px"><button class="btn" disabled={!data.site.signups_open}>Create login</button></p>
			</form>
		{/if}
		<p class="muted">Already have a login here? <a href="{data.base}/signin">Sign in</a></p>
	</div>
	<p class="muted center">This login is only for {t.theme.displayName}. It doesn't open an account at any other country's bank.</p>
</div>

<style>
	.auth {
		max-width: 440px;
		margin: 0 auto;
		padding: 10vh 16px 40px;
	}
	.center {
		text-align: center;
	}
</style>
