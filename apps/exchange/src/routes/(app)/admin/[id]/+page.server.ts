import { error } from '@sveltejs/kit';
import { requireMe, siteAct } from '$lib/server/site';
import type { Application } from '$lib/server/site';
import { str } from '$lib/server/bank';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url, params }) => {
	const me = await requireMe(locals, url);
	if (!me.is_admin) error(403, 'This page is for the JEX team.');
	const { data, error: err } = await locals.sb!.rpc('jex_admin_application', { p_id: params.id });
	if (err) error(/not found|invalid input/.test(err.message) ? 404 : 400, 'Application not found.');
	return { a: data as Application };
};

export const actions: Actions = {
	default: async ({ locals, request, params }) => {
		const f = await request.formData();
		const r = await siteAct(locals, 'jex_admin_review', { p_id: params.id, p_status: str(f, 'status'), p_note: str(f, 'note') || null });
		return r.failure ?? { message: 'Saved.' };
	}
};
