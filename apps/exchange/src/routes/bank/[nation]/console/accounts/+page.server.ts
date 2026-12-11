import { rpc } from '$lib/server/bank';
import type { BankAccount } from '$lib/bank/types';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url }) => {
	const q = url.searchParams.get('q')?.trim() || null;
	return { q, accounts: await rpc<BankAccount[]>(locals, 'cb_accounts', { p_search: q }) };
};
