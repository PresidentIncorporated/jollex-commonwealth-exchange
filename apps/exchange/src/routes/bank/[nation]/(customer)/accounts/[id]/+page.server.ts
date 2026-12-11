import { rpc } from '$lib/server/bank';
import type { BankAccount, HistoryItem } from '$lib/bank/types';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, params, url }) => {
	const before = url.searchParams.get('before');
	return await rpc<{ account: BankAccount; transfers: HistoryItem[] }>(locals, 'bank_account_history', {
		p_account: params.id,
		p_before: before ? Number(before) : null
	});
};
