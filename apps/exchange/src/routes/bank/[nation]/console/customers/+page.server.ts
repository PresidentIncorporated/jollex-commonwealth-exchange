import { rpc } from '$lib/server/bank';
import type { PageServerLoad } from './$types';

export interface CustomerRow {
	id: string;
	full_name: string;
	email: string | null;
	national_id: string | null;
	status: string;
	status_note: string | null;
	created_at: string;
	accounts: number;
	balance: string;
}

export const load: PageServerLoad = async ({ locals, url }) => {
	const status = url.searchParams.get('status') || null;
	const q = url.searchParams.get('q')?.trim() || null;
	return { status, q, customers: await rpc<CustomerRow[]>(locals, 'cb_customers', { p_status: status, p_search: q }) };
};
