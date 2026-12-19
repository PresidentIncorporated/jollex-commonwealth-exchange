// GET /swap/check-account?to=<currency>&account=<number>
// The swap form asks this while the payout account is typed: { ok: true | false | null, message }.
// Signed-in people only; it says only whether the account can receive money, never whose it is.
import { json } from '@sveltejs/kit';
import { checkPayoutAccount } from '$lib/server/swaps';
import type { RequestHandler } from './$types';

export const GET: RequestHandler = async ({ locals, url, fetch }) => {
	const headers = { 'cache-control': 'private, no-store' };
	if (!(await locals.getUser!())) return json({ ok: null, message: 'Sign in again to check the account.' }, { status: 401, headers });
	const to = (url.searchParams.get('to') ?? '').trim().toUpperCase();
	const account = (url.searchParams.get('account') ?? '').replace(/\s/g, '').toUpperCase();
	if (!/^[A-Z0-9]{2,12}$/.test(to)) return json({ ok: null, message: 'Choose the currency to receive first.' }, { status: 400, headers });
	return json(await checkPayoutAccount(fetch, to, account), { headers });
};
