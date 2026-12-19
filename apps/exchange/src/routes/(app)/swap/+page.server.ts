import { fail, redirect } from '@sveltejs/kit';
import { env } from '$env/dynamic/private';
import { requireMe } from '$lib/server/site';
import { loadMarkets } from '$lib/server/markets';
import { friendly } from '$lib/server/bank';
import { checkPayoutAccount } from '$lib/server/swaps';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url, fetch }) => {
	const me = await requireMe(locals, url);
	const { markets, dbError } = await loadMarkets(locals, fetch, me.is_admin);
	return { markets: markets.filter((m) => m.status === 'active'), dbError };
};

export const actions: Actions = {
	// Make a swap: check the payout account with the receiving bank, then lock a quote.
	start: async ({ locals, request, fetch }) => {
		if (!(await locals.getUser!())) return fail(401, { startError: 'Your session has ended. Sign in again.' });
		const f = await request.formData();
		const v = (k: string) => String(f.get(k) ?? '').trim();
		const from = v('from').toUpperCase();
		const to = v('to').toUpperCase();
		const amount = v('amount').replace(/[,\s]/g, '');
		const account = v('account').replace(/\s/g, '').toUpperCase();
		const allowance = Number(v('allowance') || 100);
		if (!from || !to || from === to) return fail(400, { startError: 'Choose two different currencies.' });
		if (!/^\d{1,15}(\.\d{1,6})?$/.test(amount)) return fail(400, { startError: 'Enter an amount like 100 or 12.50.' });
		if (!/^[A-Z0-9-]{3,60}$/.test(account)) return fail(400, { startError: `Enter the account number the ${to} should go to.` });
		if (![50, 100, 200].includes(allowance)) return fail(400, { startError: 'Choose how far the price may move.' });
		const check = await checkPayoutAccount(fetch, to, account);
		if (check.ok !== true) return fail(400, { startError: check.message });
		const { data, error } = await locals.sb!.rpc('jex_swap_create', {
			p_secret: env.JEX_SERVER_SECRET ?? '',
			p_from: from,
			p_to: to,
			p_amount: amount,
			p_payout_account: account,
			p_slippage_bps: allowance
		});
		if (error) return fail(400, { startError: friendly(error.message) });
		redirect(303, `/swap/${(data as { reference: string }).reference}`);
	}
};
