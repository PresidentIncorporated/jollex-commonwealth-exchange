import { requireMe, siteMe } from '$lib/server/site';
import { loadTickers } from '$lib/server/markets';
import type { LayoutServerLoad } from './$types';

/** The markets pages anyone can look at (read-only); everything else in (app) needs a login. */
const isPublicExchange = (path: string) => path === '/exchange' || path.startsWith('/exchange/') || path === '/banks';

export const load: LayoutServerLoad = async ({ locals, url }) => {
	const me = isPublicExchange(url.pathname) ? await siteMe(locals) : await requireMe(locals, url);
	const [tickers, { data: logos }] = await Promise.all([loadTickers(locals), locals.sb!.rpc('currency_logo_versions')]);
	const open = !!me?.applications.some((a) => a.status === 'submitted' || a.status === 'reviewing');
	return {
		user: me ? { email: me.email, is_admin: me.is_admin, admin_level: me.admin_level ?? null, is_maintainer: !!me.is_maintainer } : null,
		countries: me?.countries ?? [],
		hasOpenApplication: open,
		tickers,
		logos: (logos ?? {}) as Record<string, number>
	};
};
