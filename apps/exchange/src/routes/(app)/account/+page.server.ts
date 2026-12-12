import { requireMe, siteAct } from '$lib/server/site';
import { str } from '$lib/server/bank';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url }) => ({ me: await requireMe(locals, url) });

export const actions: Actions = {
	withdraw: async ({ locals, request }) => {
		const r = await siteAct(locals, 'jex_withdraw_application', { p_id: str(await request.formData(), 'id') });
		return r.failure ?? { message: 'Application withdrawn.' };
	}
};
