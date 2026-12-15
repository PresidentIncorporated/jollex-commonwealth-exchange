<script lang="ts">
	import { page } from '$app/state';
</script>

<div class="err">
	<div class="panel plain">
		<h1>{page.status === 403 ? 'Not allowed' : page.status === 404 ? 'Not found' : 'Something went wrong'}</h1>
		<p>{page.error?.message}</p>
		<div class="row">
			<a class="btn" href={page.data.home ?? `/bank/${page.params.nation}`}>Go to the bank's home page</a>
			{#if page.status === 403}
				<form method="POST" action="{page.data.base ?? `/bank/${page.params.nation}`}/signout"><button class="btn ghost">Sign in as someone else</button></form>
			{/if}
		</div>
	</div>
</div>

<style>
	.err {
		max-width: 560px;
		margin: 0 auto;
		padding: 10vh 16px;
	}
</style>
