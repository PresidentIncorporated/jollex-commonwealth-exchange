import { fail } from '@sveltejs/kit';
import { bankBase, str } from '$lib/server/bank';
import { RESET_COOKIE } from '$lib/server/reset';
import type { Actions } from './$types';

export const actions: Actions = {
	default: async ({ locals, request, url, cookies }) => {
		const f = await request.formData();
		const email = str(f, 'email');
		if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return fail(400, { email, error: 'Enter the email you sign in with.' });
		const base = bankBase(locals);
		const { error } = await locals.sb!.auth.resetPasswordForEmail(email, { redirectTo: `${url.origin}${base}/auth/confirm` });
		// Too many tries is the only error worth showing; anything else would tell strangers whether the email has a login.
		if (error && /rate|seconds/i.test(error.message)) return fail(429, { email, error: 'Too many tries. Wait a minute and try again.' });
		// The link comes back to /auth/confirm; this cookie tells it to go on to "choose a new password".
		cookies.set(RESET_COOKIE, '1', { path: base || '/', maxAge: 3600, httpOnly: true, sameSite: 'lax', secure: url.protocol === 'https:' });
		return { sent: email };
	}
};
