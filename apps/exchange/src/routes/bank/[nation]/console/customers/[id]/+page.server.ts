import { rpc } from '$lib/server/bank';
import { consoleActions } from '$lib/server/consoleActions';
import type { BankAccount, BankCard, HistoryItem } from '$lib/bank/types';
import type { PageServerLoad } from './$types';

interface Services {
	cards: BankCard[];
	requests: { kind: string; account_kind: string | null; account: string | null; status: string; note: string | null; decision_note: string | null; created_at: string }[];
	flags: { ref: string; reason: string; status: string; resolution: string | null; created_at: string }[];
}

export const load: PageServerLoad = async ({ locals, params }) => {
	const [main, services] = await Promise.all([rpc<{
		customer: { id: string; full_name: string; email: string | null; national_id: string | null; status: string; status_note: string | null; created_at: string; decided_at: string | null };
		accounts: BankAccount[];
		transfers: HistoryItem[];
		actions: { action: string; reason: string | null; created_at: string }[];
	}>(locals, 'cb_customer', { p_id: params.id }), rpc<Services>(locals, 'cb_customer_services', { p_id: params.id })]);
	return { ...main, services };
};

export const actions = {
	decide: consoleActions.decide,
	customerStatus: consoleActions.customerStatus,
	openAccount: consoleActions.openAccount,
	accountStatus: consoleActions.accountStatus,
	cardIssue: consoleActions.cardIssue,
	cardStatus: consoleActions.cardStatus
};
