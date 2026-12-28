import { redirect } from '@sveltejs/kit';
import { bankBase, bankHome } from '$lib/server/bank';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ locals, url }) => {
	// Not parent(): that would load the whole bank again on every click.
	const user = await locals.getUser!();
	// The home page is the bank's public website for visitors; everything else needs a login.
	if (!user && url.pathname !== bankHome(locals)) redirect(303, `${bankBase(locals)}/signin?next=${encodeURIComponent(url.pathname)}`);
};
