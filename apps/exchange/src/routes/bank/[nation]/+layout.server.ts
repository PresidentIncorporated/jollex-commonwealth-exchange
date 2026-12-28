import { error } from '@sveltejs/kit';
import { bankMe, rpc } from '$lib/server/bank';
import type { BankSite } from '$lib/bank/types';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ locals }) => {
	if (!locals.sb) error(404, 'Not found');
	// All at once; a missing or unfinished bank still answers first, whoever is signed in.
	const mine = bankMe(locals);
	mine.catch(() => {});
	const [site, user] = await Promise.all([rpc<BankSite>(locals, 'bank_site', {}), locals.getUser!()]);
	if (!site.currency || !site.set_up) error(503, 'This bank is still being set up.');
	const me = await mine;
	// base: prefix for the bank's links ('/bank/xa' now; '' on its own subdomain later). home: its front page.
	const base = locals.bankBase ?? `/bank/${locals.nation}`;
	return { site, me, user: user ? { email: user.email ?? '' } : null, base, home: base || '/' };
};
