import { error } from '@sveltejs/kit';
import { requireMe } from '$lib/server/site';
import type { Application } from '$lib/server/site';
import type { PageServerLoad } from './$types';

const STATUSES = ['submitted', 'reviewing', 'approved', 'declined', 'withdrawn'];

export const load: PageServerLoad = async ({ locals, url }) => {
	const me = await requireMe(locals, url);
	if (!me.is_admin) error(403, 'This page is for the JEX team.');
	const status = url.searchParams.get('status');
	const { data, error: err } = await locals.sb!.rpc('jex_admin_applications', {
		p_status: status && STATUSES.includes(status) ? status : null
	});
	if (err) error(400, err.message);
	return { applications: data as Application[], status: status ?? '' };
};
