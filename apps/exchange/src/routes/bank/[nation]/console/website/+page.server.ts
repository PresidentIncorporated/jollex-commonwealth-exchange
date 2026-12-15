import { fail } from '@sveltejs/kit';
import { act, rpc, str } from '$lib/server/bank';
import type { SiteContent } from '$lib/bank/types';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals }) => ({
	history: await rpc<{ version: number; published_at: string; by: string | null; content: SiteContent }[]>(locals, 'cb_site_history', {})
});

export const actions: Actions = {
	// The whole website comes as one JSON document; the database checks and cleans it.
	publish: async ({ locals, request }) => {
		const f = await request.formData();
		let content: unknown;
		try {
			content = JSON.parse(str(f, 'content'));
		} catch {
			return fail(400, { error: 'The website could not be read.' });
		}
		const r = await act<{ version: number }>(locals, 'cb_publish_site', { p_content: content });
		if (r.failure) return r.failure;
		return { message: `Published version ${r.data!.version}. Visitors see it now.` };
	}
};
