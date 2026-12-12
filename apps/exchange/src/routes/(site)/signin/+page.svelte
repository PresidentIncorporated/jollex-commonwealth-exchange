<script lang="ts">
	let { data, form } = $props();
</script>

<svelte:head><title>Sign in · JEX</title></svelte:head>

<section class="band">
	<div class="wrap narrow">
		<h1>Sign in to JEX</h1>
		<p class="lede">For people applying for their country to join, and for the JEX team.</p>
		{#if form?.error}<p class="error" role="alert">{form.error}</p>{/if}
		<form method="POST" class="form">
			<input type="hidden" name="next" value={data.next} />
			<label for="email">Email</label>
			<input id="email" name="email" type="email" autocomplete="username" required value={form?.email ?? ''} />
			<label for="password">Password</label>
			<input id="password" name="password" type="password" autocomplete="current-password" required />
			<div class="row"><button class="btn">Sign in</button></div>
		</form>
		<p>New here? <a href="/signup{data.next ? `?next=${encodeURIComponent(data.next)}` : ''}">Create a login</a></p>
		<p class="note">Looking for your bank? Each country's bank has its own login, at its own bank page.</p>
	</div>
</section>
