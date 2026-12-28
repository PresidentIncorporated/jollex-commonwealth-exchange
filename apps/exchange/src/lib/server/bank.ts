import { error, fail } from '@sveltejs/kit';
import type { BankMe } from '$lib/bank/types';

type Locals = App.Locals;

/** Prefix for a bank's own links: '/bank/xa' now, '' when it's served on its own subdomain. */
export const bankBase = (locals: Locals) => locals.bankBase ?? `/bank/${locals.nation}`;
/** A bank's front page. */
export const bankHome = (locals: Locals) => bankBase(locals) || '/';

/** Turns a database error into a sentence for the person using the page. */
export function friendly(message: string | undefined): string {
	const m = (message ?? 'Something went wrong').replace(/^ERROR:\s*/, '');
	return m.charAt(0).toUpperCase() + m.slice(1) + (/[.!?]$/.test(m) ? '' : '.');
}

/** Calls a bank function as the signed-in person. Throws a 4xx page on failure. */
export async function rpc<T = unknown>(locals: Locals, fn: string, args: Record<string, unknown>): Promise<T> {
	const { data, error: err } = await locals.sb!.rpc(fn, { p_nation: locals.nation, ...args });
	if (err) {
		if (/unknown bank/.test(err.message)) error(404, 'There is no bank at this address.');
		if (/staff only|needs the/.test(err.message)) error(403, friendly(err.message));
		error(400, friendly(err.message));
	}
	return data as T;
}

/** The signed-in person at this bank, or null. Asked once per request, while the auth server confirms the login. */
export async function bankMe(locals: Locals): Promise<BankMe | null> {
	if (!locals.hasSession) return null;
	const asked = (locals.me ??= rpc<BankMe>(locals, 'bank_me', {}));
	asked.catch(() => {}); // when the login turns out to have ended, the refusal doesn't matter
	return (await locals.getUser!()) ? ((await asked) as BankMe) : null;
}

/** For form actions: returns { ok, data } or a fail() with a friendly message. */
export async function act<T = unknown>(locals: Locals, fn: string, args: Record<string, unknown>) {
	if (!(await locals.getUser!())) return { failure: fail(401, { error: 'Your session has ended. Sign in again.' }) };
	const { data, error: err } = await locals.sb!.rpc(fn, { p_nation: locals.nation, ...args });
	locals.me = undefined;
	if (err) return { failure: fail(400, { error: friendly(err.message) }) };
	return { data: data as T };
}

export const str = (f: FormData, k: string) => {
	const v = f.get(k);
	return typeof v === 'string' ? v.trim() : '';
};
