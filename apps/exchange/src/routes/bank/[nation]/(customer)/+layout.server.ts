import { redirect } from '@sveltejs/kit';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ parent, url }) => {
	const { user, base } = await parent();
	if (!user) redirect(303, `${base}/signin${url.pathname === base ? '' : '?next=' + encodeURIComponent(url.pathname)}`);
};
