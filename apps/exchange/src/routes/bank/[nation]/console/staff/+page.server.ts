import { rpc } from '$lib/server/bank';
import { consoleActions } from '$lib/server/consoleActions';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals }) => ({
	staff: await rpc<{ user_id: string; email: string; role: string; added_at: string; you: boolean }[]>(locals, 'cb_staff', {})
});

export const actions = { staff: consoleActions.staff };
