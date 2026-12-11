import { rpc } from '$lib/server/bank';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url }) => {
	const before = url.searchParams.get('before');
	return {
		actions: await rpc<{ id: number; action: string; target: string | null; reason: string | null; details: Record<string, unknown> | null; created_at: string; staff: string | null }[]>(
			locals,
			'cb_actions',
			{ p_before: before ? Number(before) : null }
		)
	};
};
