import { requireMe, siteAct } from '$lib/server/site';
import { str } from '$lib/server/bank';
import type { CountryView, SwapView } from '$lib/types';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url }) => {
	const me = await requireMe(locals, url);
	// The countries this person runs, with where each one is on the way to being listed.
	const [countries, swaps] = await Promise.all([
		Promise.all(
			(me.countries ?? []).map(async (c) => {
				const { data } = await locals.sb!.rpc('jex_country', { p_code: c.code });
				return (data as CountryView | null) ?? null;
			})
		),
		locals.sb!.rpc('jex_my_swaps').then(({ data }) => (data as SwapView[] | null) ?? [])
	]);
	return { me, countries: countries.filter((c): c is CountryView => !!c), swaps };
};

export const actions: Actions = {
	withdraw: async ({ locals, request }) => {
		const r = await siteAct(locals, 'jex_withdraw_application', { p_id: str(await request.formData(), 'id') });
		return r.failure ?? { message: 'Application withdrawn.' };
	}
};
