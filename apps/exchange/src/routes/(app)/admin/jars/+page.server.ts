import { fail } from '@sveltejs/kit';
import { adminRpc, num, requireAdmin, run, s, type Exchange, type Link } from '$lib/server/admin';
import type { Actions, PageServerLoad } from './$types';

/** A fee typed as a percentage, in basis points; null if it isn't 0 to 10 with at most two decimals. */
function feeBps(f: FormData) {
	const v = num(f, 'fee').replace(/%$/, '');
	return /^\d{1,2}(\.\d{1,2})?$/.test(v) && +v <= 10 ? Math.round(+v * 100) : null;
}
const BAD_FEE = 'Enter the fee as a percentage from 0 to 10, with at most two decimals.';

export const load: PageServerLoad = async ({ locals, url }) => {
	await requireAdmin(locals, url);
	const [exchange, links] = await Promise.all([adminRpc<Exchange>(locals, 'jex_admin_exchange'), adminRpc<Link[]>(locals, 'jex_admin_links')]);
	return { exchange, links };
};

export const actions: Actions = {
	openPool: async ({ locals, request }) => {
		const f = await request.formData();
		const amount = num(f, 'amount');
		if (!amount || isNaN(+amount)) return fail(400, { error: 'Enter the amount as a number.', form: 'pool' });
		const fee = feeBps(f);
		if (fee === null) return fail(400, { error: BAD_FEE, form: 'pool' });
		return run(locals, 'pool', 'jex_admin_open_pool', {
			p_currency: s(f, 'currency'),
			p_currency_amount: amount,
			p_starting_cwu: null,
			p_fee_bps: fee
		}, `The ${s(f, 'currency').toUpperCase()} jar is open.`);
	},
	resize: async ({ locals, request }) => {
		const f = await request.formData();
		const amount = num(f, 'amount');
		if (!amount || isNaN(+amount)) return fail(400, { error: 'Enter the amount as a number.', form: 'resize' });
		return run(locals, 'resize', 'jex_admin_resize_pool', { p_currency: s(f, 'currency'), p_currency_amount: amount, p_cwu: null, p_reason: s(f, 'reason') },
			`The ${s(f, 'currency').toUpperCase()} jar has its new size. The change is in the ledger.`);
	},
	fee: async ({ locals, request }) => {
		const f = await request.formData();
		const fee = feeBps(f);
		if (fee === null) return fail(400, { error: BAD_FEE, form: 'fee' });
		return run(locals, 'fee', 'jex_admin_set_pool_fee', { p_currency: s(f, 'currency'), p_fee_bps: fee, p_reason: s(f, 'reason') },
			`The ${s(f, 'currency').toUpperCase()} jar's fee is now ${fee / 100}%.`);
	},
	restore: async ({ locals, request }) => {
		const f = await request.formData();
		return run(locals, 'restore', 'jex_admin_restore_pool', { p_currency: s(f, 'currency'), p_reason: s(f, 'reason') },
			`The ${s(f, 'currency').toUpperCase()} jar is back at its set size. The adjustment is in the ledger.`);
	},
	poolStatus: async ({ locals, request }) => {
		const f = await request.formData();
		return run(locals, 'status', 'jex_admin_set_pool_status', { p_currency: s(f, 'currency'), p_status: s(f, 'status'), p_reason: s(f, 'reason') || null }, 'Saved.');
	}
};
