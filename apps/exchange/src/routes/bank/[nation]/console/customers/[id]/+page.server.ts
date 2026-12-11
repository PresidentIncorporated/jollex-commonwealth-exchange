import { rpc } from '$lib/server/bank';
import { consoleActions } from '$lib/server/consoleActions';
import type { BankAccount, HistoryItem } from '$lib/bank/types';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, params }) => {
	return await rpc<{
		customer: { id: string; full_name: string; email: string | null; national_id: string | null; status: string; status_note: string | null; created_at: string; decided_at: string | null };
		accounts: BankAccount[];
		transfers: HistoryItem[];
		actions: { action: string; reason: string | null; created_at: string }[];
	}>(locals, 'cb_customer', { p_id: params.id });
};

export const actions = {
	decide: consoleActions.decide,
	customerStatus: consoleActions.customerStatus,
	openAccount: consoleActions.openAccount,
	accountStatus: consoleActions.accountStatus
};
