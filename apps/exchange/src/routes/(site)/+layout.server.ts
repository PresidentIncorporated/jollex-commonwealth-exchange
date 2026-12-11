import { loadSnapshot } from '$lib/server/snapshot';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ fetch, setHeaders, url }) => {
	// The branding studio works offline and doesn't need exchange data.
	if (url.pathname.startsWith('/theme-preview')) return { snapshot: null, dbError: null };
	const { snapshot, error } = await loadSnapshot(fetch);
	// Public data: let Vercel's edge cache it briefly.
	if (snapshot) setHeaders({ 'cache-control': 'public, max-age=0, s-maxage=30, stale-while-revalidate=60' });
	return { snapshot, dbError: error };
};
