import { siteMe } from '$lib/server/site';
import { loadMarkets } from '$lib/server/markets';
import { loadBankSites } from '$lib/server/bankSites';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, fetch }) => {
	// Public, read-only for visitors; admins also see test jars.
	const me = await siteMe(locals);
	const [markets, bankSites] = await Promise.all([loadMarkets(locals, fetch, !!me?.is_admin), loadBankSites(locals)]);
	return { ...markets, bankSites, isAdmin: !!me?.is_admin };
};
