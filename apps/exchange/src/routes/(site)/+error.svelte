<script lang="ts">
	import { page } from '$app/state';
</script>

<svelte:head><title>{page.status === 404 ? 'Not found' : 'Error'} · JEX</title></svelte:head>

<section class="band">
	<div class="wrap narrow">
		<h1>{page.status === 403 ? 'Not allowed' : page.status === 404 ? 'Page not found' : 'Something went wrong'}</h1>
		<p class="lede">{page.error?.message}</p>
		<p><a class="btn" href="/">Go to the home page</a></p>
	</div>
</section>
