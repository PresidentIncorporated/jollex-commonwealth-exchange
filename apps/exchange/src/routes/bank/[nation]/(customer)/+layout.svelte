<script lang="ts">
	import Shell from '$lib/bank/Shell.svelte';
	import { bankTheme } from '$lib/bank/theme';
	import { label } from '@jex/core';
	let { data, children } = $props();
	const t = $derived(bankTheme(data.site));
	const banking = $derived(data.me?.customer && ['active', 'frozen'].includes(data.me.customer.status));
	const items = $derived(
		banking
			? [
					{ href: data.base, label: 'Overview' },
					...data.me!.accounts.map((a) => ({
						href: `${data.base}/accounts/${a.id}`,
						label: a.kind === 'savings' ? label(t.theme, 'savings', 'Savings') : label(t.theme, 'checking', 'Checking')
					})),
					{ href: `${data.base}/send`, label: 'Send money' }
				]
			: [{ href: data.base, label: 'Your application' }]
	);
</script>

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
