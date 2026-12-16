import { dev } from '$app/environment';
import { error, json, type RequestHandler } from '@sveltejs/kit';
import { env } from '$env/dynamic/private';
import { TEST_PASSWORD } from '$lib/devLogins';

/**
 * The account switcher exists only under `vite dev` AND against a database that isn't a hosted
 * Supabase project (the TrueNAS test DB or a local stack). Production builds have `dev` = false,
 * so none of this ships; `pnpm dev:exchange` against the live database doesn't get it either.
 */
export function devLoginsEnabled(): boolean {
	if (!dev) return false;
	try {
		return !/\.supabase\.(co|com|in)$/i.test(new URL(env.SUPABASE_URL ?? '').hostname);
	} catch {
		return false;
	}
}

/** POST { email } signs in as that test login here (JEX site or this bank); { email: '' } signs out. */
export const devLoginHandler: RequestHandler = async ({ locals, request }) => {
	if (!devLoginsEnabled()) error(404, 'Not found');
	const { email, password } = (await request.json().catch(() => ({}))) as { email?: string; password?: string };
	await locals.sb!.auth.signOut({ scope: 'local' });
	if (!email) return json({ ok: true, email: null });
	const { data, error: err } = await locals.sb!.auth.signInWithPassword({ email: email.trim(), password: password || TEST_PASSWORD });
	if (err) return json({ ok: false, error: err.message }, { status: 400 });
	return json({ ok: true, email: data.user.email });
};
