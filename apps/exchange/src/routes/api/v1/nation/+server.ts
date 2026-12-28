import { bearer, dbProblem, ok, problem, rpc } from '$lib/server/api';
import type { Tier } from '@jex/core';
import { tradingLimitCwu } from '$lib/server/api';
import type { RequestHandler } from './$types';

type Nation = {
	code: string;
	name: string;
	membership: string;
	tier: Tier;
	currency: { code: string; decimals: number } | null;
	[k: string]: unknown;
};

export const GET: RequestHandler = async ({ request, fetch }) => {
	const key = bearer(request);
	if (!key) return problem(401, 'invalid_key', 'Send your API key as: Authorization: Bearer jex_…');
	const r = await rpc<Nation>(fetch, 'jex_api_nation', { p_key: key });
	if ('error' in r) return dbProblem(r.error);
	return ok({ ...r.data, trading_limit_cwu: tradingLimitCwu(r.data.tier) });
};
