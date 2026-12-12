import { loadSnapshot } from './snapshot';
import type { AppMarket, Ticker } from '$lib/types';
export type { AppMarket, Ticker };

/** Jars for the signed-in area: JEX admins also see test (sandbox) jars, everyone else the public ones. */
export async function loadMarkets(locals: App.Locals, fetchFn: typeof fetch, isAdmin: boolean) {
	if (isAdmin) {
		const { data, error } = await locals.sb!.rpc('jex_admin_exchange');
		if (!error) {
			const ex = data as { reserve_micro: string; markets: AppMarket[] };
			return { markets: ex.markets, reserve: ex.reserve_micro as string | null, dbError: null as string | null };
		}
	}
	const { snapshot, error } = await loadSnapshot(fetchFn);
	return { markets: (snapshot?.markets ?? []) as AppMarket[], reserve: snapshot?.cwu.reserve_micro ?? null, dbError: error };
}

/** Price now, 24h change and a sparkline per jar (same visibility rules as the markets). */
export async function loadTickers(locals: App.Locals): Promise<Ticker[]> {
	const { data, error } = await locals.sb!.rpc('exchange_tickers');
	if (error || !Array.isArray(data)) return [];
	return (data as Ticker[]).map((t) => ({
		...t,
		price: Number(t.price),
		price_24h_ago: Number(t.price_24h_ago),
		change_24h: Number(t.change_24h),
		spark: (t.spark ?? []).map(Number)
	}));
}
