import { adminRpc, requireAdmin, type Application } from '$lib/server/admin';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ locals, url }) => {
	await requireAdmin(locals, url);
	const apps = await adminRpc<Application[]>(locals, 'jex_admin_applications', { p_status: null });
	return { pendingApplications: apps.filter((a) => a.status === 'submitted' || a.status === 'reviewing').length };
};
