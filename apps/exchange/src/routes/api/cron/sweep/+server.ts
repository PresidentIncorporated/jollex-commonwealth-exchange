import { env } from '$env/dynamic/private';
import { ok, problem } from '$lib/server/api';
import { sweep } from '$lib/server/swaps';
import type { RequestHandler } from './$types';

/**
 * Daily safety net (vercel.json crons): ask every connected bank for deposits and send every
 * payout still owed. Vercel calls it with `Authorization: Bearer $CRON_SECRET`.
 */
export const GET: RequestHandler = async ({ request, fetch }) => {
	const want = env.CRON_SECRET;
	if (!want || request.headers.get('authorization') !== `Bearer ${want}`) return problem(401, 'unauthorized', 'Not allowed.');
	return ok(await sweep(fetch));
};
