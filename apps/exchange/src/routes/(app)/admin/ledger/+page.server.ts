import { adminRpc, requireAdmin, type Exchange } from '$lib/server/admin';
import type { PageServerLoad } from './$types';

export type Entry = {
	id: string;
	kind: string;
	memo: string | null;
	created_at: string;
	reverses: string | null;
	postings: { account: string; account_kind: string; currency: string; decimals: number; amount: string }[];
};
export type Account = { label: string; kind: string; currency: string; decimals: number; balance: string; locked: boolean; nation: string | null; is_sandbox: boolean; entries: number };
export type Activity = { id: number; at: string; who: string | null; action: string; nation: string | null; currency: string | null; reason: string | null; details: Record<string, unknown> | null; journal: string | null };

const VIEWS = ['entries', 'accounts', 'activity'] as const;
const PAGE = 50;

export const load: PageServerLoad = async ({ locals, url }) => {
	await requireAdmin(locals, url);
	const q = url.searchParams;
	const view = (VIEWS as readonly string[]).includes(q.get('view') ?? '') ? (q.get('view') as (typeof VIEWS)[number]) : 'entries';
	const currency = (q.get('currency') ?? '').toUpperCase();
	const kind = q.get('kind') ?? '';
	const before = q.get('before');
	const exchange = await adminRpc<Exchange>(locals, 'jex_admin_exchange');
	const currencies = exchange.nations.map((n) => n.currency?.code).filter((c): c is string => !!c);
	if (view === 'accounts') return { view, currencies, accounts: await adminRpc<Account[]>(locals, 'jex_admin_accounts') };
	if (view === 'activity') {
		const activity = await adminRpc<Activity[]>(locals, 'jex_admin_activity', { p_before: before ? Number(before) : null, p_limit: PAGE });
		return { view, currencies, activity, more: activity.length === PAGE };
	}
	const entries = await adminRpc<Entry[]>(locals, 'jex_admin_ledger', {
		p_currency: currencies.includes(currency) || currency === 'CWU' ? currency : null,
		p_kind: kind || null,
		p_before: before || null,
		p_limit: PAGE
	});
	return { view, currencies, entries, currency, kind, more: entries.length === PAGE };
};
