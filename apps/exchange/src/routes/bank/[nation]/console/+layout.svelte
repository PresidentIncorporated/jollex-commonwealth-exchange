<script lang="ts">
	import Shell from '$lib/bank/Shell.svelte';
	import { bankTheme } from '$lib/bank/theme';
	let { data, children } = $props();
	const t = $derived(bankTheme(data.site));
	const c = $derived(`${data.base}/console`);
	const items = $derived([
		{ href: c, label: 'Overview' },
		{ href: `${c}/customers`, label: 'Customers', badge: data.overview.pending.length },
		{ href: `${c}/accounts`, label: 'Accounts' },
		{ href: `${c}/transactions`, label: 'Transactions' },
		{ href: `${c}/money`, label: 'Money supply' },
		{ href: `${c}/audit`, label: 'Audit log' },
		{ href: `${c}/staff`, label: 'Staff' },
		{ href: `${c}/website`, label: 'Website' },
		{ href: `${c}/branding`, label: 'Branding' }
	]);
</script>

<Shell
	theme={t.theme}
	{items}
	area="Central bank console"
	email={data.user?.email}
	role={data.me?.staff_role}
	switchTo={{ href: data.home, label: '← Customer view' }}
	signoutAction="{data.base}/signout"
>
	{@render children()}
</Shell>
