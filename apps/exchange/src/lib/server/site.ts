import { fail, redirect } from '@sveltejs/kit';
import type { AdminLevel } from '$lib/adminLevel';
import { friendly } from './bank';

export type Application = {
	id: string;
	contact_email: string;
	contact_name: string;
	contact_role: string;
	country_name: string;
	website: string;
	founded: string;
	citizens: number;
	government: string;
	currency_name: string;
	currency_code: string;
	bank_mode: 'hosted' | 'connected' | 'undecided';
	vouching_member: string | null;
	rule_changes: string | null;
	notes: string | null;
	status: 'submitted' | 'reviewing' | 'approved' | 'declined' | 'withdrawn';
	review_note: string | null;
	reviewed_at: string | null;
	reviewed_by_email?: string | null;
	created_at: string;
	updated_at: string;
};
export type SiteMe = {
	email: string;
	is_admin: boolean;
	admin_level?: AdminLevel | null;
	is_maintainer?: boolean;
	/** Countries this person runs on JEX (representative or hosted-bank governor). */
	countries?: { code: string; name: string }[];
	applications: Application[];
};

/** The signed-in person on the JEX site, or null. */
export async function siteMe(locals: App.Locals): Promise<SiteMe | null> {
	if (!locals.hasSession) return null;
	// Asked once per request, at the same time as the auth server confirms the login.
	const ask = async () => {
		const { data, error } = await locals.sb!.rpc('jex_me');
		return error ? null : data;
	};
	locals.me ??= ask();
	const [user, me] = await Promise.all([locals.getUser!(), locals.me]);
	return user ? (me as SiteMe | null) : null;
}

/** Page loads that need a signed-in person: send others to sign in, then back. */
export async function requireMe(locals: App.Locals, url: URL): Promise<SiteMe> {
	const me = await siteMe(locals);
	if (!me) redirect(303, `/signin?next=${encodeURIComponent(url.pathname + url.search)}`);
	return me;
}

/** Calls a site function from a form action; returns { failure } or { data }. */
export async function siteAct<T = unknown>(locals: App.Locals, fn: string, args: Record<string, unknown> = {}) {
	if (!(await locals.getUser!())) return { failure: fail(401, { error: 'Your session has ended. Sign in again.' }) };
	const { data, error } = await locals.sb!.rpc(fn, args);
	locals.me = undefined;
	if (error) return { failure: fail(400, { error: friendly(error.message) }) };
	return { data: data as T };
}

/** Only same-site paths, never the banks (they have their own logins). */
export const safeNext = (next: string | null | undefined) =>
	next && next.startsWith('/') && !next.startsWith('//') && !next.startsWith('/bank/') ? next : '/exchange';
