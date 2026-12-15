import { redirect } from '@sveltejs/kit';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ parent, url }) => {
	const { user, base, home } = await parent();
	// The home page is the bank's public website for visitors; everything else needs a login.
	if (!user && url.pathname !== home) redirect(303, `${base}/signin?next=${encodeURIComponent(url.pathname)}`);
};
