<script lang="ts">
	import '../../app.css';
	import '$lib/proposal/proposal.css';
	import SiteHeader from '$lib/components/SiteHeader.svelte';
	import SiteFooter from '$lib/components/SiteFooter.svelte';
	import type { Snippet } from 'svelte';

	let { children, data }: { children: Snippet; data: { user: { email: string; is_admin: boolean } | null } } = $props();
</script>

<SiteHeader user={data.user} />

<main id="main">
	{@render children()}
</main>

<SiteFooter />
