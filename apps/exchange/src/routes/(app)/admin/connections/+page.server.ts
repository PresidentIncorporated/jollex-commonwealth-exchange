import { fail } from '@sveltejs/kit';
import { siteAct } from '$lib/server/site';
import { adminRpc, requireAdmin, run, s, type ApiKeys, type Link } from '$lib/server/admin';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url }) => {
	await requireAdmin(locals, url);
	const [links, api] = await Promise.all([adminRpc<Link[]>(locals, 'jex_admin_links'), adminRpc<ApiKeys>(locals, 'jex_admin_api_keys')]);
	return { links, api };
};

export const actions: Actions = {
	issueKey: async ({ locals, request }) => {
		const f = await request.formData();
		const r = await siteAct<{ key: string }>(locals, 'jex_admin_issue_api_key', { p_nation: s(f, 'nation'), p_label: s(f, 'label') });
		if (r.failure) return fail(r.failure.status, { ...r.failure.data, form: 'key' });
		// Shown once, only to this admin, never stored in plain text.
		return { form: 'key', ok: 'Key created. Copy it now: it will not be shown again.', key: r.data.key };
	},
	revokeKey: async ({ locals, request }) => run(locals, 'keys', 'jex_admin_revoke_api_key', { p_id: s(await request.formData(), 'id') }, 'Key revoked.')
};
