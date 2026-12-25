import { hasLevel, LEVEL_INFO, type AdminLevel } from '$lib/adminLevel';
import { error, fail } from '@sveltejs/kit';
import { requireMe, siteAct, type Application } from './site';
import type { AppMarket } from '$lib/types';
import type { Tier } from '@jex/core';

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
	/** The jar has trades outstanding (it's away from its set size). */
	jar_traded: boolean;
	has_bank: boolean;
	governors: string[];
};
export type Exchange = {
	reserve_micro: string;
	nations: AdminNation[];
	markets: (AppMarket & { is_sandbox: boolean; paused_reason: string | null; set_currency: string; at_set_size: boolean })[];
	approved_applications: { id: string; country_name: string; currency_name: string; currency_code: string; bank_mode: string; contact_email: string }[];
};
/** `jex_admin_links()`: every country's bank connection and what still blocks its listing. */
export type Link = {
	code: string;
	name: string;
	membership: 'hosted' | 'connected';
	is_sandbox: boolean;
	currency: string | null;
	decimals: number | null;
	listed: boolean;
	link_status: 'none' | 'unverified' | 'verified' | 'failed' | 'hosted' | 'not_set_up';
	base_url: string | null;
	bank_name: string | null;
	jex_account_number: string | null;
	balance: string | null;
	last_check_at: string | null;
	blocker: string | null;
	reps: string[];
};
export type ApiKeys = {
	keys: { id: string; nation_code: string; nation_name: string; label: string; prefix: string; created_at: string; revoked_at: string | null; last_used_at: string | null }[];
	statements: { nation_code: string; nation_name: string; currency: string; decimals: number; reported_balance: string; expected_balance: string; matches: boolean; as_of: string; received_at: string }[];
};
export type { Application };

/** Every /admin page: JEX admins only. */
export async function requireAdmin(locals: App.Locals, url: URL, need: AdminLevel = 'viewer') {
	const me = await requireMe(locals, url);
	if (!me.is_admin) error(403, 'This page is for the JEX team.');
	if (!hasLevel(me.admin_level, need)) error(403, `This needs the ${LEVEL_INFO[need].label} level.`);
	return me;
}

/** Calls an admin function in a page load; a failure becomes an error page. */
export async function adminRpc<T>(locals: App.Locals, fn: string, args: Record<string, unknown> = {}): Promise<T> {
	const { data, error: err } = await locals.sb!.rpc(fn, args);
	if (err) error(400, err.message);
	return data as T;
}

/** Runs an admin function from a form and tags the result with the form it came from. */
export async function run(locals: App.Locals, form: string, fn: string, args: Record<string, unknown>, ok: string) {
	const r = await siteAct(locals, fn, args);
	if (r.failure) return fail(r.failure.status, { ...r.failure.data, form });
	return { ok, form };
}

export const s = (f: FormData, k: string) => String(f.get(k) ?? '').trim();
export const num = (f: FormData, k: string) => s(f, k).replace(/[,\s]/g, '');
