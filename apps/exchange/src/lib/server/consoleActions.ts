import { fail } from '@sveltejs/kit';
import { validateTheme, type NationTheme } from '@jex/core';
import { act, str } from './bank';

type Ev = { locals: App.Locals; request: Request };
const err = (r: { failure?: ReturnType<typeof fail> }) => r.failure;

/** Console form actions, shared by the pages that offer them. Every one is checked again in SQL. */
export const consoleActions = {
	decide: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const approve = str(f, 'approve') === 'yes';
		const r = await act<{ status: string; account?: string }>(locals, 'cb_customer_decide', {
			p_id: str(f, 'id'),
			p_approve: approve,
			p_note: str(f, 'note') || null
		});
		return err(r) ?? { message: approve ? `Approved. Checking account ${r.data!.account} is open.` : 'Application declined.' };
	},
	customerStatus: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const r = await act(locals, 'cb_customer_set_status', { p_id: str(f, 'id'), p_status: str(f, 'status'), p_reason: str(f, 'reason') });
		return err(r) ?? { message: `Customer is now ${str(f, 'status')}.` };
	},
	openAccount: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const r = await act<{ number: string }>(locals, 'cb_open_account', { p_customer: str(f, 'id'), p_kind: str(f, 'kind') });
		return err(r) ?? { message: `Opened ${str(f, 'kind')} account ${r.data!.number}.` };
	},
	accountStatus: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const r = await act<{ number: string; status: string }>(locals, 'cb_set_account_status', {
			p_account: str(f, 'account'),
			p_status: str(f, 'status'),
			p_reason: str(f, 'reason')
		});
		return err(r) ?? { message: `Account ${r.data!.number} is now ${r.data!.status}.` };
	},
	reverse: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const r = await act<{ ref: string }>(locals, 'cb_reverse', { p_ref: str(f, 'ref'), p_reason: str(f, 'reason') });
		return err(r) ?? { message: `Reversed ${str(f, 'ref')}. Reversal reference ${r.data!.ref}.` };
	},
	transfer: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const r = await act<{ ref: string }>(locals, 'cb_transfer', {
			p_from_number: str(f, 'from'),
			p_to_number: str(f, 'to'),
			p_amount: str(f, 'amount').replace(/,/g, ''),
			p_reason: str(f, 'reason')
		});
		return err(r) ?? { message: `Transfer done. Reference ${r.data!.ref}.` };
	},
	money: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const r = await act<{ ref: string }>(locals, 'cb_money_supply', {
			p_action: str(f, 'action'),
			p_amount: str(f, 'amount').replace(/,/g, ''),
			p_reason: str(f, 'reason')
		});
		return err(r) ?? { message: `${str(f, 'action') === 'mint' ? 'Created' : 'Removed'} money. Reference ${r.data!.ref}.` };
	},
	staff: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const role = str(f, 'role');
		const r = await act(locals, 'cb_staff_set', { p_email: str(f, 'email'), p_role: role === 'remove' ? null : role });
		return err(r) ?? { message: role === 'remove' ? 'Staff member removed.' : 'Staff role saved.' };
	},
	requestDecide: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const approve = str(f, 'approve') === 'yes';
		const r = await act<{ result: { account?: string; card?: string } | null }>(locals, 'cb_request_decide', {
			p_id: str(f, 'id'),
			p_approve: approve,
			p_note: str(f, 'note') || null
		});
		if (r.failure) return r.failure;
		const x = r.data!.result;
		if (!approve) return { message: 'Request declined. The customer sees your note.' };
		const kind = str(f, 'kind');
		return {
			message:
				kind === 'open_account' ? `Approved. Account ${x?.account} is open.` : kind === 'card' ? `Approved. Card ending ${x?.card} issued.` : `Approved. Account ${x?.account} is closed.`
		};
	},
	flagResolve: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const r = await act(locals, 'cb_flag_resolve', { p_id: str(f, 'id'), p_resolution: str(f, 'resolution') });
		return err(r) ?? { message: 'Report answered. The customer sees your answer.' };
	},
	alertDecide: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const action = str(f, 'action');
		const r = await act(locals, 'cb_alert_decide', { p_id: str(f, 'id'), p_action: action, p_note: str(f, 'note') });
		return err(r) ?? { message: action === 'freeze' ? 'Account frozen and alert closed.' : 'Alert dismissed.' };
	},
	monitorSet: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const num = (k: string) => str(f, k).replace(/,/g, '') || null;
		for (const k of ['large', 'volume']) {
			const v = num(k);
			if (v !== null && !/^\d+(\.\d+)?$/.test(v)) return fail(400, { error: 'Amounts must be numbers (leave a box empty to turn that rule off).' });
		}
		const count = num('count');
		if (count !== null && !/^\d+$/.test(count)) return fail(400, { error: 'The number of payments must be a whole number.' });
		const r = await act(locals, 'cb_monitor_set', {
			p_large: num('large'),
			p_daily_count: count === null ? null : Number(count),
			p_daily_volume: num('volume')
		});
		return err(r) ?? { message: 'Monitoring rules saved. They apply to payments from now on.' };
	},
	cardIssue: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const r = await act<{ last4: string; account: string }>(locals, 'cb_card_issue', { p_account_number: str(f, 'account') });
		return err(r) ?? { message: `Card ending ${r.data!.last4} issued for ${r.data!.account}.` };
	},
	cardStatus: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		const status = str(f, 'status');
		const r = await act(locals, 'cb_card_set_status', { p_card: str(f, 'id'), p_status: status, p_reason: str(f, 'reason') });
		return err(r) ?? { message: status === 'active' ? 'Card unfrozen.' : status === 'frozen' ? 'Card frozen.' : 'Card cancelled.' };
	},
	publish: async ({ locals, request }: Ev) => {
		const f = await request.formData();
		let theme: NationTheme;
		try {
			theme = JSON.parse(str(f, 'theme'));
		} catch {
			return fail(400, { error: 'That design could not be read.' });
		}
		const problems = validateTheme(theme);
		if (problems.length) return fail(400, { error: problems.join('; ') });
		const r = await act<{ version: number }>(locals, 'cb_publish_theme', { p_theme: theme });
		return err(r) ?? { message: `Published version ${r.data!.version}. Your customers see it now.` };
	}
};
