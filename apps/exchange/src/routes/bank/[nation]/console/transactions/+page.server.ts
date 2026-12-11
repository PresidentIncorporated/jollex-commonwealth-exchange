import { rpc } from '$lib/server/bank';
import { consoleActions } from '$lib/server/consoleActions';
import type { PageServerLoad } from './$types';

export interface TransferRow {
	id: number;
	ref: string;
	kind: string;
	amount: string;
	note: string | null;
	created_at: string;
	reverses: string | null;
	from_number: string;
	from_name: string;
	to_number: string;
	to_name: string;
	reversed: boolean;
}

export const load: PageServerLoad = async ({ locals, url }) => {
	const q = url.searchParams.get('q')?.trim() || null;
	const before = url.searchParams.get('before');
	return { q, transfers: await rpc<TransferRow[]>(locals, 'cb_transfers', { p_search: q, p_before: before ? Number(before) : null }) };
};

export const actions = { reverse: consoleActions.reverse, transfer: consoleActions.transfer };
