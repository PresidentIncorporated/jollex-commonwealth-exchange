import { adminRpc, requireAdmin, type Exchange, type Link } from '$lib/server/admin';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url }) => {
	await requireAdmin(locals, url);
	const [exchange, links] = await Promise.all([adminRpc<Exchange>(locals, 'jex_admin_exchange'), adminRpc<Link[]>(locals, 'jex_admin_links')]);
	return { exchange, links };
};
