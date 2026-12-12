import { requireMe } from '$lib/server/site';
import { loadTickers } from '$lib/server/markets';
import type { LayoutServerLoad } from './$types';

// Everything in (app) is for signed-in people only.
export const load: LayoutServerLoad = async ({ locals, url }) => {
	const me = await requireMe(locals, url);
	const open = me.applications.some((a) => a.status === 'submitted' || a.status === 'reviewing');
	return {
		user: { email: me.email, is_admin: me.is_admin, is_maintainer: !!me.is_maintainer },
		countries: me.countries ?? [],
		hasOpenApplication: open,
		tickers: await loadTickers(locals)
	};
};
