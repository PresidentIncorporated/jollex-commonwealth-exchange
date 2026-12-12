import { requireMe } from '$lib/server/site';
import { loadSnapshot } from '$lib/server/snapshot';
import type { Market } from '$lib/types';
import type { PageServerLoad } from './$types';

type AdminMarket = Market & { is_sandbox: boolean; paused_reason: string | null };

export const load: PageServerLoad = async ({ locals, url, fetch }) => {
	const me = await requireMe(locals, url);
	// JEX admins also see test (sandbox) jars; everyone else sees the public markets.
	if (me.is_admin) {
		const { data, error } = await locals.sb!.rpc('jex_admin_exchange');
		if (!error) {
			const ex = data as { reserve_micro: string; markets: AdminMarket[] };
			return { markets: ex.markets, reserve: ex.reserve_micro, dbError: null, isAdmin: true };
		}
	}
	const { snapshot, error } = await loadSnapshot(fetch);
	return { markets: snapshot?.markets ?? [], reserve: snapshot?.cwu.reserve_micro ?? null, dbError: error, isAdmin: me.is_admin };
};
