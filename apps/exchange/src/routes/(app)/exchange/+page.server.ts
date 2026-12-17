import { siteMe } from '$lib/server/site';
import { loadMarkets } from '$lib/server/markets';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, fetch }) => {
	// Public, read-only for visitors; admins also see test jars.
	const me = await siteMe(locals);
	return { ...(await loadMarkets(locals, fetch, !!me?.is_admin)), isAdmin: !!me?.is_admin };
};
