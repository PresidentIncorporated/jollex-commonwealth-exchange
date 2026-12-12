<script lang="ts">
	let { data, form } = $props();
</script>

<svelte:head><title>Create a login · JEX</title></svelte:head>

<section class="band">
	<div class="wrap narrow">
		{#if form?.sent}
			<h1>Check your email</h1>
			<p class="ok">We sent a link to <b>{form.email}</b>. Open it to confirm your email, then you can sign in.</p>
		{:else}
			<h1>Create a JEX login</h1>
			<p class="lede">You need one to apply for your country to join. It is separate from any bank login.</p>
			{#if form?.error}<p class="error" role="alert">{form.error}</p>{/if}
			<form method="POST" class="form">
				<input type="hidden" name="next" value={data.next} />
				<label for="email">Email</label>
				<input id="email" name="email" type="email" autocomplete="email" required value={form?.email ?? ''} />
				<label for="password">Password</label>
				<p class="hint" id="pw-hint">At least 10 characters.</p>
				<input id="password" name="password" type="password" autocomplete="new-password" minlength="10" required aria-describedby="pw-hint" />
				<div class="row"><button class="btn">Create login</button></div>
			</form>
			<p>Already have one? <a href="/signin">Sign in</a></p>
		{/if}
	</div>
</section>
