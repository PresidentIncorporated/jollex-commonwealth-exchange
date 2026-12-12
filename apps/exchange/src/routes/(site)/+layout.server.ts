import { loadSnapshot } from '$lib/server/snapshot';
import { siteMe } from '$lib/server/site';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ fetch, url, locals }) => {
	const me = await siteMe(locals);
	const user = me ? { email: me.email, is_admin: me.is_admin } : null;
	// The branding studio works offline and doesn't need exchange data.
	if (url.pathname.startsWith('/theme-preview')) return { snapshot: null, dbError: null, user };
	// No edge caching: the header shows who is signed in.
	const { snapshot, error } = await loadSnapshot(fetch);
	return { snapshot, dbError: error, user };
};
