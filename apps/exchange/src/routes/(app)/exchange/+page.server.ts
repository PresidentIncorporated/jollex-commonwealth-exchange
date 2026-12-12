import { requireMe } from '$lib/server/site';
import { loadMarkets } from '$lib/server/markets';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url, fetch }) => {
	const me = await requireMe(locals, url);
	return { ...(await loadMarkets(locals, fetch, me.is_admin)), isAdmin: me.is_admin };
};
