import { error } from '@sveltejs/kit';
import { rpc } from '$lib/server/bank';
import type { BankMe, BankSite } from '$lib/bank/types';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ locals }) => {
	if (!locals.sb) error(404, 'Not found');
	const site = await rpc<BankSite>(locals, 'bank_site', {});
	if (!site.currency) error(503, 'This bank is still being set up.');
	const user = await locals.getUser!();
	const me = user ? await rpc<BankMe>(locals, 'bank_me', {}) : null;
	return { site, me, user: user ? { email: user.email ?? '' } : null, base: `/bank/${locals.nation}` };
};
