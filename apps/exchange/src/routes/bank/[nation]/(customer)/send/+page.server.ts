import { fail, redirect } from '@sveltejs/kit';
import { act, bankHome, bankMe, str } from '$lib/server/bank';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals }) => {
	const me = await bankMe(locals);
	if (me?.customer?.status !== 'active' && me?.customer?.status !== 'frozen') redirect(303, bankHome(locals));
};

const AMOUNT = /^\d+(\.\d+)?$/;

export const actions: Actions = {
	// Step 1: look up who the number belongs to, then show the confirmation screen.
	review: async ({ locals, request }) => {
		const f = await request.formData();
		const values = { from: str(f, 'from'), to: str(f, 'to'), amount: str(f, 'amount').replace(/,/g, ''), note: str(f, 'note') };
		if (!AMOUNT.test(values.amount) || Number(values.amount) <= 0) return fail(400, { ...values, error: 'Enter an amount above zero.' });
		const r = await act<{ number: string; name: string }>(locals, 'bank_lookup', { p_number: values.to });
		if (r.failure) return fail(400, { ...values, error: (r.failure.data as { error: string }).error });
		return { ...values, to: r.data!.number, toName: r.data!.name, confirm: true };
	},
	// Step 2: send.
	send: async ({ locals, request }) => {
		const f = await request.formData();
		const values = { from: str(f, 'from'), to: str(f, 'to'), amount: str(f, 'amount'), note: str(f, 'note') };
		const r = await act<{ ref: string; amount: string; to_name: string }>(locals, 'bank_send', {
			p_from: values.from,
			p_to_number: values.to,
			p_amount: values.amount,
			p_note: values.note || null
		});
		if (r.failure) return fail(400, { ...values, error: (r.failure.data as { error: string }).error });
		return { sent: r.data };
	}
};
