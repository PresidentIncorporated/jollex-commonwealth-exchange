import { rpc } from '$lib/server/bank';
import { consoleActions } from '$lib/server/consoleActions';
import type { BankCard } from '$lib/bank/types';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url }) => {
	const q = url.searchParams.get('q')?.trim() || null;
	return { q, cards: await rpc<BankCard[]>(locals, 'cb_cards', { p_search: q }) };
};

export const actions = { cardIssue: consoleActions.cardIssue, cardStatus: consoleActions.cardStatus };
