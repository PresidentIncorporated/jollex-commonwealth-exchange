import { act, rpc, str } from '$lib/server/bank';
import type { Actions, PageServerLoad } from './$types';

export type SwapBill = {
	reference: string;
	status: string;
	payable: boolean;
	expires_at: string;
	amount: string;
	to_code: string;
	to_decimals: number;
	quoted_out: string;
	jex_number: string | null;
	customer: string | null;
};

// One-click swap payment: JEX's swap page opens this in a new tab. Everything about the payment
// (JEX's account, the exact amount, the reference) comes from the swap itself; the customer only
// picks the account to pay from and authorizes.
export const load: PageServerLoad = async ({ locals, params, setHeaders }) => {
	setHeaders({ 'cache-control': 'private, no-store' });
	const bill = await rpc<SwapBill>(locals, 'bank_swap_bill', { p_ref: params.ref });
	return { bill };
};

export const actions: Actions = {
	pay: async ({ locals, params, request }) => {
		const f = await request.formData();
		const r = await act<{ ref: string; amount: string; swap_status: string; reference: string }>(locals, 'bank_pay_swap', {
			p_from: str(f, 'from'),
			p_ref: params.ref
		});
		if (r.failure) return r.failure;
		return { paid: r.data };
	}
};
