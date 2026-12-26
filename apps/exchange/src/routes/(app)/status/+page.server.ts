import { error } from '@sveltejs/kit';
import { env } from '$env/dynamic/private';
import { dbSchema } from '$lib/server/dbSchema';
import { requireMe, siteAct } from '$lib/server/site';
import type { Actions, PageServerLoad } from './$types';

export type Check = { name: string; state: 'ok' | 'warn' | 'fail'; detail: string; ms?: number };

export type OpsStatus = {
	checked_at: string;
	database: { postgres: string; latest_migration: string | null; size_bytes: number };
	integrity: {
		cwu_total_micro: string;
		cwu_expected_micro: string;
		unbalanced_journals: number;
		overdrawn_accounts: number;
		jars_below_start: number;
		bank_ledgers_off: number;
		guards: { table: string; trigger: string; enabled: boolean }[] | null;
	};
	api: { active_keys: number; keys_used_24h: number; statements_24h: number };
	connected: {
		code: string; name: string; tier: string; is_sandbox: boolean; currency: string | null; decimals: number | null;
		jar: 'active' | 'paused' | null; active_keys: number; last_key_use: string | null; expected_balance: string | null;
		last_statement: { reported: string; expected: string; matches: boolean; as_of: string; received_at: string } | null;
	}[];
	hosted: {
		code: string; name: string; tier: string; is_sandbox: boolean; currency: string | null; decimals: number | null;
		jar: 'active' | 'paused' | null; has_bank: boolean; governors: number; staff: number; customers_active: number;
		customers_pending: number; accounts: number; frozen_accounts: number; money_supply: string | null;
		transfers_24h: number; last_transfer_at: string | null; theme_version: number | null; theme_updated_at: string | null;
	}[];
	open_applications: number;
	recent_incidents: { nation: string; kind: string; severity: string; summary: string; created_at: string }[];
	team: { admins: string[]; maintainers: { email: string; added_at: string }[] };
};

async function timed<T>(f: () => Promise<T>): Promise<[T | null, number, string | null]> {
	const t = performance.now();
	try {
		const v = await f();
		return [v, Math.round(performance.now() - t), null];
	} catch (e) {
		return [null, Math.round(performance.now() - t), e instanceof Error ? e.message : 'failed'];
	}
}

export const load: PageServerLoad = async ({ locals, url, fetch }) => {
	const me = await requireMe(locals, url);
	if (!me.is_maintainer) error(403, 'This page is for JEX developers and maintainers.');
	const base = env.SUPABASE_URL ?? '';
	const key = env.SUPABASE_PUBLISHABLE_KEY ?? '';

	const [[ops, dbMs, dbErr], [auth, authMs, authErr], [rates, apiMs, apiErr], [snap, snapMs, snapErr]] = await Promise.all([
		timed(async () => {
			const { data, error: e } = await locals.sb!.rpc('jex_ops_status');
			if (e) throw new Error(e.message);
			return data as OpsStatus;
		}),
		timed(async () => {
			const r = await fetch(`${base}/auth/v1/health`, { headers: { apikey: key }, signal: AbortSignal.timeout(6000) });
			if (!r.ok) throw new Error(`HTTP ${r.status}`);
			return (await r.json()) as { version?: string };
		}),
		timed(async () => {
			const r = await fetch('/api/v1/rates');
			if (!r.ok) throw new Error(`HTTP ${r.status}`);
			return (await r.json()) as { currencies: unknown[] };
		}),
		timed(async () => {
			const r = await fetch(`${base}/rest/v1/rpc/exchange_public_snapshot`, {
				method: 'POST',
				headers: { apikey: key, 'Content-Type': 'application/json', 'Content-Profile': dbSchema() },
				body: '{}',
				signal: AbortSignal.timeout(6000)
			});
			if (!r.ok) throw new Error(`HTTP ${r.status}`);
			return true;
		})
	]);

	const slow = (ms: number) => (ms > 1500 ? 'warn' : 'ok') as Check['state'];
	const checks: Check[] = [
		{ name: 'Database', state: dbErr ? 'fail' : slow(dbMs), detail: dbErr ?? `Postgres ${ops?.database.postgres}`, ms: dbMs },
		{ name: 'Sign-in service', state: authErr ? 'fail' : slow(authMs), detail: authErr ?? (auth?.version ? `Auth ${auth.version}` : 'Answering'), ms: authMs },
		{ name: 'Public data', state: snapErr ? 'fail' : slow(snapMs), detail: snapErr ?? 'exchange_public_snapshot answers', ms: snapMs },
		{ name: 'API v1', state: apiErr ? 'fail' : slow(apiMs), detail: apiErr ?? `/api/v1/rates lists ${rates?.currencies.length ?? 0} jars`, ms: apiMs }
	];

	const host = (() => {
		try {
			return new URL(base).host;
		} catch {
			return '';
		}
	})();
	const isProdDb = host.endsWith('.supabase.co');
	const deploy = {
		where: env.VERCEL ? 'Vercel' : 'Local dev server',
		environment: env.VERCEL_ENV ?? (isProdDb ? 'production database' : 'test database'),
		region: env.VERCEL_REGION ?? null,
		commit: env.VERCEL_GIT_COMMIT_SHA?.slice(0, 7) ?? null,
		url: env.VERCEL_URL ?? null,
		node: (globalThis as { process?: { version?: string } }).process?.version ?? 'unknown',
		database: isProdDb ? `Supabase ${host.split('.')[0]}` : `Test database (${host})`,
		dbRef: isProdDb ? host.split('.')[0] : null
	};

	return { ops, checks, deploy, isDirector: me.admin_level === 'director' };
};

export const actions: Actions = {
	maintainer: async ({ locals, request }) => {
		const f = await request.formData();
		const on = f.get('on') === '1';
		const r = await siteAct(locals, 'jex_admin_set_maintainer', { p_email: String(f.get('email') ?? '').trim(), p_on: on });
		return r.failure ?? { ok: on ? 'Maintainer added.' : 'Maintainer removed.' };
	}
};
