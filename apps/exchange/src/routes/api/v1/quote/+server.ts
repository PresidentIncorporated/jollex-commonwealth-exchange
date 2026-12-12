import { CWU_DECIMALS, TIER_RULES, quoteCrossSwap, type Pool } from '@jex/core';
import { ok, parseUnits, problem, unitsToString } from '$lib/server/api';
import { loadSnapshot } from '$lib/server/snapshot';
import { crossRate } from '$lib/rates';
import type { Market } from '$lib/types';
import type { RequestHandler } from './$types';

const pool = (m: Market): Pool => ({
	currencyReserve: BigInt(m.currency_reserve),
	cwuReserve: BigInt(m.cwu_reserve),
	startingCwu: BigInt(m.starting_cwu),
	feeBps: m.fee_bps
});

export const GET: RequestHandler = async ({ url, fetch }) => {
	const from = (url.searchParams.get('from') ?? '').toUpperCase();
	const to = (url.searchParams.get('to') ?? '').toUpperCase();
	if (!from || !to) return problem(400, 'bad_request', 'Give both from and to currency codes.');
	if (from === to) return problem(400, 'bad_request', 'from and to must be different currencies.');

	const { snapshot, error } = await loadSnapshot(fetch);
	if (!snapshot) return problem(503, 'unavailable', error ?? 'The exchange database could not be reached.');
	const a = snapshot.markets.find((m) => m.code === from);
	const b = snapshot.markets.find((m) => m.code === to);
	if (!a || !b) return problem(404, 'unknown_currency', `No jar for ${!a ? from : to}.`);
	for (const m of [a, b]) {
		if (m.status !== 'active') return problem(409, 'jar_paused', `The ${m.code} jar is paused.`);
		if (m.tier === 'suspended') return problem(409, 'suspended', `${m.nation_name} is suspended.`);
	}

	const amount = parseUnits(url.searchParams.get('amount'), a.decimals);
	if (!amount || amount <= 0n) return problem(400, 'bad_request', `amount must be a positive number with at most ${a.decimals} decimal places.`);

	let q;
	try {
		q = quoteCrossSwap(pool(a), pool(b), amount);
	} catch (e) {
		return problem(400, 'bad_request', e instanceof Error ? e.message : 'That amount cannot be quoted.');
	}
	if (q.amountOut <= 0n) return problem(409, 'no_liquidity', `The ${a.code} jar has no CWU that sellers can take yet, or the amount is too small.`);

	// Buying B pays CWU into B's jar; paid-in CWU may not pass B's trading limit.
	const paidInAfter = q.to.pool.cwuReserve - q.to.pool.startingCwu;
	const limit = TIER_RULES[b.tier].tradingLimit;
	const mid = crossRate(a, b);
	const got = Number(unitsToString(q.amountOut, b.decimals));
	const paid = Number(unitsToString(q.from.amountIn, a.decimals));

	return ok({
		from: a.code,
		to: b.code,
		amount_in: unitsToString(q.from.amountIn, a.decimals),
		amount_out: unitsToString(q.amountOut, b.decimals),
		rate: paid ? Number((got / paid).toPrecision(8)) : 0,
		mid_rate: Number(mid.toPrecision(8)),
		price_impact: mid && paid ? Number((1 - got / paid / mid).toFixed(6)) : null,
		fees_bps: { [a.code]: a.fee_bps, [b.code]: b.fee_bps },
		via_cwu: unitsToString(q.from.amountOut, CWU_DECIMALS),
		capped: q.capped,
		within_trading_limit: paidInAfter <= limit,
		note: q.capped
			? `Only part of the amount can be sold: the ${a.code} jar pays out only CWU that buyers paid in.`
			: 'A quote, not a promise: prices move with every trade.'
	});
};
