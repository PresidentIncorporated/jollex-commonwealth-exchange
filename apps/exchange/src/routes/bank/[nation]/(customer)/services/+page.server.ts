import { redirect } from '@sveltejs/kit';
import { act, bankHome, bankMe, rpc, str } from '$lib/server/bank';
import type { BankCard, BankFlag, BankRequest } from '$lib/bank/types';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals }) => {
	const services = rpc<{ requests: BankRequest[]; cards: BankCard[]; flags: BankFlag[] }>(locals, 'bank_services', {});
	services.catch(() => {}); // someone without an account is sent home instead
	const me = await bankMe(locals);
	if (me?.customer?.status !== 'active' && me?.customer?.status !== 'frozen') redirect(303, bankHome(locals));
	return await services;
};

const ASKED: Record<string, string> = {
	open_account: 'Request sent. The central bank will open the account once they approve it.',
	card: 'Request sent. Your card appears here once the central bank approves it.',
	close_account: 'Request sent. The central bank will close the account once they approve it.'
};

export const actions: Actions = {
	request: async ({ locals, request }) => {
		const f = await request.formData();
		const kind = str(f, 'kind');
		const r = await act(locals, 'bank_request', {
			p_kind: kind,
			p_account: str(f, 'account') || null,
			p_account_kind: str(f, 'account_kind') || null,
			p_note: str(f, 'note') || null
		});
		return r.failure ?? { message: ASKED[kind] ?? 'Request sent.' };
	},
	withdraw: async ({ locals, request }) => {
		const f = await request.formData();
		const r = await act(locals, 'bank_request_withdraw', { p_id: str(f, 'id') });
		return r.failure ?? { message: 'Request withdrawn.' };
	},
	freeze: async ({ locals, request }) => {
		const f = await request.formData();
		const frozen = str(f, 'frozen') === 'yes';
		const r = await act(locals, 'bank_card_set_frozen', { p_card: str(f, 'id'), p_frozen: frozen });
		return r.failure ?? { message: frozen ? 'Card frozen. Nobody can use it until you unfreeze it.' : 'Card unfrozen.' };
	},
	reveal: async ({ locals, request }) => {
		const f = await request.formData();
		const r = await act<BankCard>(locals, 'bank_card_reveal', { p_card: str(f, 'id') });
		return r.failure ?? { revealed: { id: r.data!.id, number: r.data!.number } };
	},
	nameDisplay: async ({ locals, request }) => {
		const f = await request.formData();
		const r = await act<{ shown_as: string }>(locals, 'bank_set_name_display', { p_choice: str(f, 'name_display') });
		return r.failure ?? { message: `Saved. People you pay now see your name as "${r.data!.shown_as}".` };
	},
	unflag: async ({ locals, request }) => {
		const f = await request.formData();
		const r = await act(locals, 'bank_flag_withdraw', { p_id: str(f, 'id') });
		return r.failure ?? { message: 'Report withdrawn.' };
	}
};
