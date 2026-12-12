import { fail } from '@sveltejs/kit';
import { adminRpc, num, requireAdmin, run, s, type Exchange, type Link } from '$lib/server/admin';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url }) => {
	await requireAdmin(locals, url);
	const [exchange, links] = await Promise.all([adminRpc<Exchange>(locals, 'jex_admin_exchange'), adminRpc<Link[]>(locals, 'jex_admin_links')]);
	return { exchange, links };
};

export const actions: Actions = {
	openPool: async ({ locals, request }) => {
		const f = await request.formData();
		const amount = num(f, 'amount');
		const start = num(f, 'starting_cwu');
		if (!amount || !start || isNaN(+amount) || isNaN(+start)) return fail(400, { error: 'Enter both amounts as numbers.', form: 'pool' });
		return run(locals, 'pool', 'jex_admin_open_pool', {
			p_currency: s(f, 'currency'),
			p_currency_amount: amount,
			p_starting_cwu: start,
			p_fee_bps: Number(s(f, 'fee_bps') || 30)
		}, `The ${s(f, 'currency').toUpperCase()} jar is open.`);
	},
	poolStatus: async ({ locals, request }) => {
		const f = await request.formData();
		return run(locals, 'status', 'jex_admin_set_pool_status', { p_currency: s(f, 'currency'), p_status: s(f, 'status'), p_reason: s(f, 'reason') || null }, 'Saved.');
	}
};
