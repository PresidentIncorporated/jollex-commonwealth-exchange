import { CWU_DECIMALS, TIER_RULES } from '@jex/core';
import { ok, problem, unitsToString } from '$lib/server/api';
import { loadSnapshot } from '$lib/server/snapshot';
import { crossRate, priceInCwuNumber } from '$lib/rates';
import type { RequestHandler } from './$types';

export const GET: RequestHandler = async ({ fetch }) => {
	const { snapshot, error } = await loadSnapshot(fetch);
	if (!snapshot) return problem(503, 'unavailable', error ?? 'The exchange database could not be reached.');
	const markets = snapshot.markets;
	const rates: Record<string, Record<string, number>> = {};
	for (const a of markets.filter((m) => m.status === 'active')) {
		rates[a.code] = {};
		for (const b of markets.filter((m) => m.status === 'active' && m.code !== a.code)) rates[a.code][b.code] = Number(crossRate(a, b).toPrecision(8));
	}
	return ok(
		{
			generated_at: snapshot.generated_at,
			note: 'Mid prices before the fee. Rates are 1 unit of the outer currency in units of the inner one. Amounts are exact decimal strings.',
			currencies: markets.map((m) => ({
				code: m.code,
				name: m.name,
				symbol: m.symbol,
				decimals: m.decimals,
				nation: { code: m.nation_code, name: m.nation_name, tier: m.tier },
				status: m.status,
				fee_bps: m.fee_bps,
				price_in_cwu: Number(priceInCwuNumber(m).toPrecision(8)),
				jar: {
					currency: unitsToString(BigInt(m.currency_reserve), m.decimals),
					cwu: unitsToString(BigInt(m.cwu_reserve), CWU_DECIMALS),
					paid_in_cwu: unitsToString(BigInt(m.paid_in_cwu), CWU_DECIMALS),
					trading_limit_cwu: unitsToString(BigInt(TIER_RULES[m.tier].tradingLimit), CWU_DECIMALS)
				},
				opened_at: m.opened_at
			})),
			rates
		},
		{ cache: 'public, max-age=15' }
	);
};
