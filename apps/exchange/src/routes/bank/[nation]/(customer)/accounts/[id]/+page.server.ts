import { act, rpc, str } from '$lib/server/bank';
import type { BankAccount, HistoryItem } from '$lib/bank/types';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, params, url }) => {
	const before = url.searchParams.get('before');
	return await rpc<{ account: BankAccount; transfers: HistoryItem[] }>(locals, 'bank_account_history', {
		p_account: params.id,
		p_before: before ? Number(before) : null
	});
};

export const actions: Actions = {
	// Report a payment to the central bank.
	report: async ({ locals, request }) => {
		const f = await request.formData();
		const r = await act(locals, 'bank_flag', { p_transfer: Number(str(f, 'transfer')), p_reason: str(f, 'reason') });
		if (r.failure) return r.failure;
		return { message: 'Reported. The central bank will look into it; follow it on Cards & requests.' };
	}
};
