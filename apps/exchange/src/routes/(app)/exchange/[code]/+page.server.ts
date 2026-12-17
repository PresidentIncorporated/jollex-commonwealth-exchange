import { error } from '@sveltejs/kit';
import { siteMe } from '$lib/server/site';
import { loadMarkets } from '$lib/server/markets';
import { loadBankSites } from '$lib/server/bankSites';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, fetch, params }) => {
	// Public, read-only for visitors; admins also see test jars.
	const me = await siteMe(locals);
	const code = params.code.toUpperCase();
	const { markets } = await loadMarkets(locals, fetch, !!me?.is_admin);
	const market = markets.find((m) => m.code === code);
	if (!market) error(404, `There is no ${code} market.`);
	const [h, bankSites] = await Promise.all([locals.sb!.rpc('exchange_price_history', { p_code: code }), loadBankSites(locals)]);
	const hist = (h.data ?? { points: [], volume_24h_cwu: '0', trades_24h: 0 }) as {
		points: [number, number | string][];
		volume_24h_cwu: string;
		trades_24h: number;
	};
	return {
		market,
		bankSite: bankSites[market.nation_code] ?? null,
		markets,
		points: hist.points.map(([t, p]) => [Number(t), Number(p)] as [number, number]),
		volume: hist.volume_24h_cwu,
		trades: hist.trades_24h
	};
};
