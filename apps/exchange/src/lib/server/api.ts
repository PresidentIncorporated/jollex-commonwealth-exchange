import { json } from '@sveltejs/kit';
import { CWU_DECIMALS, TIER_RULES, type Tier } from '@jex/core';
import { env } from '$env/dynamic/private';
import { dbSchema } from '$lib/server/dbSchema';

/** Every API response is JSON, never cached by browsers unless a route says so. */
export function ok(body: unknown, init: { status?: number; cache?: string } = {}) {
	return json(body, {
		status: init.status ?? 200,
		headers: {
			'cache-control': init.cache ?? 'no-store',
			'access-control-allow-origin': '*'
		}
	});
}

export function problem(status: number, code: string, message: string) {
	return ok({ error: { code, message } }, { status });
}

/** The API key from `Authorization: Bearer jex_…`, or null. */
export function bearer(request: Request): string | null {
	const h = request.headers.get('authorization') ?? '';
	const m = /^Bearer\s+(jex_[0-9a-f]{64})\s*$/i.exec(h);
	return m ? m[1].toLowerCase() : null;
}

/**
 * Calls a database function with the publishable key only (no user session).
 * The jex_api_* functions check the API key themselves.
 */
export async function rpc<T>(fetchFn: typeof fetch, fn: string, args: Record<string, unknown>): Promise<{ data: T } | { error: string }> {
	const url = env.SUPABASE_URL;
	const key = env.SUPABASE_PUBLISHABLE_KEY;
	if (!url || !key) return { error: 'The exchange database is not configured.' };
	try {
		const res = await fetchFn(`${url}/rest/v1/rpc/${fn}`, {
			method: 'POST',
			headers: { apikey: key, 'Content-Type': 'application/json', 'Content-Profile': dbSchema() },
			body: JSON.stringify(args),
			signal: AbortSignal.timeout(8000)
		});
		const body = await res.json().catch(() => null);
		if (!res.ok) return { error: (body && typeof body.message === 'string' && body.message) || `database error ${res.status}` };
		return { data: body as T };
	} catch {
		return { error: 'The exchange database could not be reached.' };
	}
}

/** Turns a database error into an API problem: bad keys are 401, the rest 400 / 503. */
export function dbProblem(message: string) {
	if (message === 'invalid API key') return problem(401, 'invalid_key', 'The API key is missing, wrong or revoked.');
	if (message.startsWith('The exchange database')) return problem(503, 'unavailable', message);
	if (message.startsWith('too many')) return problem(429, 'rate_limited', message);
	return problem(400, 'bad_request', message.charAt(0).toUpperCase() + message.slice(1) + (message.endsWith('.') ? '' : '.'));
}

/** '12.5' with 2 decimals → 1250n. Null if it isn't a plain positive number with at most that many decimals. */
export function parseUnits(s: string | null, decimals: number): bigint | null {
	if (!s) return null;
	const m = /^(\d{1,15})(?:\.(\d+))?$/.exec(s.trim());
	if (!m) return null;
	const frac = m[2] ?? '';
	if (frac.length > decimals) return null;
	return BigInt(m[1]) * 10n ** BigInt(decimals) + BigInt(frac.padEnd(decimals, '0') || '0');
}

/** A level's trading limit in CWU as an exact decimal string; null = no limit (Trusted). */
export function tradingLimitCwu(tier: Tier): string | null {
	const limit = TIER_RULES[tier].tradingLimit;
	return limit === null ? null : unitsToString(limit, CWU_DECIMALS);
}

/** 1250n with 2 decimals → '12.50'. Exact, no rounding, no thousands separators. */
export function unitsToString(minor: bigint, decimals: number): string {
	const neg = minor < 0n;
	const abs = neg ? -minor : minor;
	if (decimals === 0) return (neg ? '-' : '') + abs.toString();
	const s = abs.toString().padStart(decimals + 1, '0');
	return (neg ? '-' : '') + s.slice(0, -decimals) + '.' + s.slice(-decimals);
}
