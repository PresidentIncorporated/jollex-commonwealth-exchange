import { act, str } from '$lib/server/bank';
import type { Actions } from './$types';

export const actions: Actions = {
	apply: async ({ locals, request }) => {
		const f = await request.formData();
		const r = await act(locals, 'bank_apply', { p_full_name: str(f, 'full_name'), p_national_id: str(f, 'national_id') || null });
		return r.failure ?? { applied: true };
	},
	// The customer's own order for their accounts.
	order: async ({ locals, request }) => {
		const f = await request.formData();
		const ids = f.getAll('id').filter((v): v is string => typeof v === 'string');
		const r = await act(locals, 'bank_order_accounts', { p_ids: ids });
		return r.failure ?? { ordered: true };
	}
};
