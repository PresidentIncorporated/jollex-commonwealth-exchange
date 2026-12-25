import { fail } from '@sveltejs/kit';
import { adminRpc, requireAdmin, run, s } from '$lib/server/admin';
import { sendPayouts, sweep } from '$lib/server/swaps';
import type { SwapView } from '$lib/types';
import type { Actions, PageServerLoad } from './$types';

export type AdminPayout = {
	id: string; purpose: 'swap' | 'refund'; currency: string; decimals: number; amount: string; to_account: string;
	status: 'pending' | 'failed'; attempts: number; last_error: string | null; reference: string | null; created_at: string;
};
export type HeldDeposit = { id: string; currency: string; decimals: number; amount: string; reference: string | null; note: string | null; received_at: string };

export const load: PageServerLoad = async ({ locals, url }) => {
	await requireAdmin(locals, url);
	const d = await adminRpc<{ swaps: SwapView[]; payouts: AdminPayout[]; held: HeldDeposit[] }>(locals, 'jex_admin_swaps', { p_limit: 100 });
	return d;
};

export const actions: Actions = {
	// Ask every connected bank for deposits and send every payout still owed.
	sweep: async ({ locals, url, fetch }) => {
		await requireAdmin(locals, url, 'manager');
		const r = await sweep(fetch);
		const msg = `Checked ${r.deposits.banks} bank${r.deposits.banks === 1 ? '' : 's'}: ${r.deposits.new} new deposit${r.deposits.new === 1 ? '' : 's'}. Payouts: ${r.payouts.sent} sent, ${r.payouts.failed} refused, ${r.payouts.waiting} still waiting.`;
		const errs = [...r.deposits.errors, ...r.payouts.errors];
		return errs.length ? fail(502, { error: `${msg} Problems: ${errs.slice(0, 4).join('; ')}`, form: 'sweep' }) : { ok: msg, form: 'sweep' };
	},
	retry: async ({ locals, request, fetch }) => {
		const f = await request.formData();
		const r = await run(locals, 'retry', 'jex_admin_retry_payout', { p_id: s(f, 'id'), p_to_account: s(f, 'to_account') || null }, 'The payout is being tried again.');
		if (!('status' in r)) await sendPayouts(fetch);
		return r;
	},
	returnDeposit: async ({ locals, request, fetch }) => {
		const f = await request.formData();
		const r = await run(locals, 'return', 'jex_admin_return_deposit', { p_id: s(f, 'id'), p_to_account: s(f, 'to_account'), p_reason: s(f, 'reason') }, 'The money is on its way back.');
		if (!('status' in r)) await sendPayouts(fetch);
		return r;
	}
};
