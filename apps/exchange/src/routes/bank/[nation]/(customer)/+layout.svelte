<script lang="ts">
	import Shell from '$lib/bank/Shell.svelte';
	import PublicSite from '$lib/bank/PublicSite.svelte';
	import { siteContent } from '$lib/bank/site';
	import { bankTheme } from '$lib/bank/theme';
	import { label } from '@jex/core';
	let { data, children } = $props();
	const t = $derived(bankTheme(data.site));
	const banking = $derived(data.me?.customer && ['active', 'frozen'].includes(data.me.customer.status));
	const pages = $derived(siteContent(data.site).pages.filter((p) => p.in_menu).map((p) => ({ href: `${data.base}/p/${p.slug}`, label: p.title })));
	const items = $derived([
		...(banking
			? [
					{ href: data.home, label: 'Overview' },
					...data.me!.accounts.map((a) => ({
						href: `${data.base}/accounts/${a.id}`,
						label: a.kind === 'savings' ? label(t.theme, 'savings', 'Savings') : label(t.theme, 'checking', 'Checking')
					})),
					{ href: `${data.base}/send`, label: 'Send money' },
					{ href: `${data.base}/services`, label: 'Cards & requests' }
				]
			: [{ href: data.home, label: 'Your application' }]),
		...pages
	]);
</script>

{#if !data.user}
	<PublicSite site={data.site} base={data.base} signedIn={false}>{@render children()}</PublicSite>
{:else}
<Shell
	theme={t.theme}
	{items}
	email={data.user?.email}
	role={data.me?.customer?.full_name ?? null}
	switchTo={data.me?.staff_role ? { href: `${data.base}/console`, label: '→ Central bank console' } : null}
	signoutAction="{data.base}/signout"
>
	{@render children()}
</Shell>
{/if}
