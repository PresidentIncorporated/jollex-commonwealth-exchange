import { siteMe } from '$lib/server/site';
import { loadMarkets } from '$lib/server/markets';
import { loadBankSites } from '$lib/server/bankSites';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, fetch }) => {
	// Public, read-only for visitors; admins also see test jars.
	const load = async () => {
		const isAdmin = !!(await siteMe(locals))?.is_admin;
		return { ...(await loadMarkets(locals, fetch, isAdmin)), isAdmin };
	};
	const [markets, bankSites] = await Promise.all([load(), loadBankSites(locals)]);
	return { ...markets, bankSites };
};
