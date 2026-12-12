import { redirect } from '@sveltejs/kit';
import { requireMe, siteAct } from '$lib/server/site';
import { str } from '$lib/server/bank';
import type { Actions, PageServerLoad } from './$types';

const FIELDS = ['contact_name', 'contact_role', 'country_name', 'website', 'founded', 'citizens', 'government',
	'currency_name', 'currency_code', 'bank_mode', 'vouching_member', 'rule_changes', 'notes'] as const;

export const load: PageServerLoad = async ({ locals, url }) => {
	const me = await requireMe(locals, url);
	const open = me.applications.find((a) => a.status === 'submitted' || a.status === 'reviewing');
	return { email: me.email, open: open ? { country: open.country_name } : null };
};

export const actions: Actions = {
	default: async ({ locals, request }) => {
		const f = await request.formData();
		// Hidden field people can't see: bots fill it in.
		if (str(f, 'company')) redirect(303, '/account');
		const values = Object.fromEntries(FIELDS.map((k) => [k, str(f, k)]));
		const r = await siteAct(locals, 'jex_apply', { p: values });
		if (r.failure) return { ...r.failure, data: { ...r.failure.data, values } };
		redirect(303, '/account?sent=1');
	}
};
