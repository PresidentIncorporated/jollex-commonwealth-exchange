import { createServerClient } from '@supabase/ssr';
import { redirect, type Handle } from '@sveltejs/kit';
import { env } from '$env/dynamic/private';

// /bank/<code>/… is a hosted nation's bank. Each nation gets its OWN session:
// a cookie named for the nation and limited to that nation's path, so signing in
// at one country's bank never signs you in (or out) at another's.
const BANK_PATH = /^\/bank\/([a-zA-Z]{2})(?=\/|$)/;
// The JEX site itself (applications, admin) has its own session cookie, separate from every bank.
const SITE_COOKIE = 'jex-site';

function client(event: Parameters<Handle>[0]['event'], name: string, path: string) {
	const secure = event.url.protocol === 'https:';
	return createServerClient(env.SUPABASE_URL!, env.SUPABASE_PUBLISHABLE_KEY!, {
		cookieOptions: { name, path, sameSite: 'lax', secure, httpOnly: true },
		cookies: {
			getAll: () => event.cookies.getAll(),
			setAll: (list) => {
				for (const { name: n, value, options } of list) {
					// The browser never needs these cookies: everything goes through the server.
					event.cookies.set(n, value, { ...options, path, httpOnly: true, sameSite: 'lax', secure });
				}
			}
		}
	});
}

export const handle: Handle = async ({ event, resolve }) => {
	// The API uses API keys, never login cookies.
	if (event.url.pathname.startsWith('/api/')) return resolve(event);
	const m = BANK_PATH.exec(event.url.pathname);
	if (m) {
		const code = m[1].toLowerCase();
		if (m[1] !== code) redirect(308, event.url.pathname.replace(BANK_PATH, `/bank/${code}`) + event.url.search);
		const sb = client(event, `jex-bank-${code}`, `/bank/${code}`);
		let cached: Promise<import('@supabase/supabase-js').User | null> | undefined;
		event.locals.nation = code;
		event.locals.sb = sb;
		event.locals.getUser = () =>
			(cached ??= sb.auth.getUser().then(({ data, error }) => (error ? null : data.user)));
	} else {
		const sb = client(event, SITE_COOKIE, '/');
		const hasSession = event.cookies.getAll().some((c) => c.name.startsWith(SITE_COOKIE));
		let cached: Promise<import('@supabase/supabase-js').User | null> | undefined;
		event.locals.sb = sb;
		// Skip the auth server round trip for visitors who were never signed in.
		event.locals.getUser = () =>
			(cached ??= hasSession ? sb.auth.getUser().then(({ data, error }) => (error ? null : data.user)) : Promise.resolve(null));
	}
	const response = await resolve(event);
	const personal = m || event.url.pathname.startsWith('/admin') || event.cookies.getAll().some((c) => c.name.startsWith(SITE_COOKIE));
	if (personal) {
		// Personal pages (banks, admin, anyone signed in): never cache them anywhere.
		response.headers.set('cache-control', 'private, no-store');
		response.headers.set('x-frame-options', 'DENY');
	}
	return response;
};
