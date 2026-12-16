import { devLoginsEnabled } from '$lib/server/devLogin';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ locals, url }) => {
	// Production returns here, before touching `url`, so this load never re-runs on navigation.
	if (!devLoginsEnabled()) return { devLogins: null };
	void url.pathname; // dev only: re-run on every navigation so the switcher knows where it is
	const user = await locals.getUser?.();
	return { devLogins: { base: locals.bankBase ?? null, nation: locals.nation ?? null, email: user?.email ?? null } };
};
