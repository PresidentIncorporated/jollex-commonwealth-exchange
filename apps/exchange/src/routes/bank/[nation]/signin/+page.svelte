<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
</script>

<div class="auth">
	<div class="panel plain">
		<h1>{t.theme.displayName}</h1>
		<p class="muted">Sign in to your {data.site.nation.name.replace(/\s*\(.*\)$/, '')} bank account.</p>
		{#if data.expired}<p class="alert">Your session has ended. Sign in again.</p>{/if}
		{#if form?.error}<p class="alert" role="alert">{form.error}</p>{/if}
		<form method="POST">
			<input type="hidden" name="next" value={data.next} />
			<label for="email">Email</label>
			<input id="email" name="email" type="email" autocomplete="username" required value={form?.email ?? ''} />
			<label for="password">Password</label>
			<input id="password" name="password" type="password" autocomplete="current-password" required />
			<p class="forgot"><a href="{data.base}/forgot">Forgot your password?</a></p>
			<p style="margin-top:16px"><button class="btn">Sign in</button></p>
		</form>
		<p class="muted">New here? <a href="{data.base}/signup">Open an account</a></p>
	</div>
	<p class="muted center">Your login works only at this bank. Other countries' banks have their own.</p>
</div>

<style>
	.auth {
		max-width: 440px;
		margin: 0 auto;
		padding: 10vh 16px 40px;
	}
	.forgot {
		margin: 6px 0 0;
		font-size: 13px;
	}
	.center {
		text-align: center;
	}
</style>
