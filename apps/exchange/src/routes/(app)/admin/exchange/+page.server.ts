import { error, fail } from '@sveltejs/kit';
import { requireMe, siteAct } from '$lib/server/site';
import type { Market } from '$lib/types';
import type { Tier } from '@jex/core';
import type { Actions, PageServerLoad } from './$types';

export type AdminMarket = Market & { is_sandbox: boolean; paused_reason: string | null };
export type AdminNation = {
	code: string;
	name: string;
	membership: 'hosted' | 'connected';
	tier: Tier;
	is_sandbox: boolean;
	suspension_reason: string | null;
	joined_at: string;
	currency: { code: string; name: string; symbol: string; decimals: number } | null;
	has_pool: boolean;
	has_bank: boolean;
	governors: string[];
};
export type Exchange = {
	reserve_micro: string;
	nations: AdminNation[];
	markets: AdminMarket[];
	approved_applications: { id: string; country_name: string; currency_name: string; currency_code: string; bank_mode: string; contact_email: string }[];
};

export const load: PageServerLoad = async ({ locals, url }) => {
	const me = await requireMe(locals, url);
	if (!me.is_admin) error(403, 'This page is for the JEX team.');
	const { data, error: err } = await locals.sb!.rpc('jex_admin_exchange');
	if (err) error(400, err.message);
	return { exchange: data as Exchange };
};

/** Runs an admin function and tags the result with the form it came from, so the page shows it there. */
async function run(locals: App.Locals, form: string, fn: string, args: Record<string, unknown>, ok: string) {
	const r = await siteAct(locals, fn, args);
	if (r.failure) return fail(r.failure.status, { ...r.failure.data, form });
	return { ok, form };
}

const s = (f: FormData, k: string) => String(f.get(k) ?? '').trim();
const num = (f: FormData, k: string) => s(f, k).replace(/[,\s]/g, '');

export const actions: Actions = {
	addNation: async ({ locals, request }) => {
		const f = await request.formData();
		const p = {
			code: s(f, 'code'),
			name: s(f, 'name'),
			membership: s(f, 'membership'),
			tier: s(f, 'tier') || 'member',
			currency_code: s(f, 'currency_code'),
			currency_name: s(f, 'currency_name'),
			symbol: s(f, 'symbol'),
			decimals: Number(s(f, 'decimals') || 2)
		};
		return run(locals, 'nation', 'jex_admin_add_nation', { p }, `Added ${p.name}.`);
	},
	openPool: async ({ locals, request }) => {
		const f = await request.formData();
		const amount = num(f, 'amount');
		const start = num(f, 'starting_cwu');
		if (!amount || !start || isNaN(+amount) || isNaN(+start)) return fail(400, { error: 'Enter both amounts as numbers.', form: 'pool' });
		return run(locals, 'pool', 'jex_admin_open_pool', {
			p_currency: s(f, 'currency'),
			p_currency_amount: amount,
			p_starting_cwu: start,
			p_fee_bps: Number(s(f, 'fee_bps') || 30)
		}, `The ${s(f, 'currency').toUpperCase()} jar is open.`);
	},
	poolStatus: async ({ locals, request }) => {
		const f = await request.formData();
		return run(locals, 'status', 'jex_admin_set_pool_status', {
			p_currency: s(f, 'currency'),
			p_status: s(f, 'status'),
			p_reason: s(f, 'reason') || null
		}, 'Saved.');
	},
	setTier: async ({ locals, request }) => {
		const f = await request.formData();
		return run(locals, 'tier', 'jex_admin_set_tier', {
			p_nation: s(f, 'nation'),
			p_tier: s(f, 'tier'),
			p_reason: s(f, 'reason') || null
		}, 'Saved.');
	},
	setupBank: async ({ locals, request }) => {
		const f = await request.formData();
		return run(locals, 'bank', 'jex_setup_hosted_bank', { p_nation: s(f, 'nation'), p_governor_email: s(f, 'governor') }, `The bank is set up. It's at /bank/${s(f, 'nation').toLowerCase()}.`);
	}
};
