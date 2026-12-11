import { createServerClient } from '@supabase/ssr';
import { redirect, type Handle } from '@sveltejs/kit';
import { env } from '$env/dynamic/private';

// /bank/<code>/… is a hosted nation's bank. Each nation gets its OWN session:
// a cookie named for the nation and limited to that nation's path, so signing in
// at one country's bank never signs you in (or out) at another's.
const BANK_PATH = /^\/bank\/([a-zA-Z]{2})(?=\/|$)/;

export const handle: Handle = async ({ event, resolve }) => {
	const m = BANK_PATH.exec(event.url.pathname);
	if (m) {
		const code = m[1].toLowerCase();
		if (m[1] !== code) redirect(308, event.url.pathname.replace(BANK_PATH, `/bank/${code}`) + event.url.search);
		const path = `/bank/${code}`;
		const secure = event.url.protocol === 'https:';
		const sb = createServerClient(env.SUPABASE_URL!, env.SUPABASE_PUBLISHABLE_KEY!, {
			cookieOptions: { name: `jex-bank-${code}`, path, sameSite: 'lax', secure, httpOnly: true },
			cookies: {
				getAll: () => event.cookies.getAll(),
				setAll: (list) => {
					for (const { name, value, options } of list) {
						// The browser never needs these cookies: everything goes through the server.
						event.cookies.set(name, value, { ...options, path, httpOnly: true, sameSite: 'lax', secure });
					}
				}
			}
		});
		let cached: Promise<import('@supabase/supabase-js').User | null> | undefined;
		event.locals.nation = code;
		event.locals.sb = sb;
		event.locals.getUser = () =>
			(cached ??= sb.auth.getUser().then(({ data, error }) => (error ? null : data.user)));
	}
	const response = await resolve(event);
	if (m) {
		// Bank pages are personal: never cache them anywhere.
		response.headers.set('cache-control', 'private, no-store');
		response.headers.set('x-frame-options', 'DENY');
	}
	return response;
};
