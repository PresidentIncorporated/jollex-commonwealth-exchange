import { fail, redirect } from '@sveltejs/kit';
import { str } from '$lib/server/bank';
import { safeNext } from '$lib/server/site';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url }) => {
	if (await locals.getUser!()) redirect(303, safeNext(url.searchParams.get('next')));
	return { next: url.searchParams.get('next') ?? '' };
};

export const actions: Actions = {
	default: async ({ locals, request, url }) => {
		const f = await request.formData();
		const email = str(f, 'email');
		const password = typeof f.get('password') === 'string' ? (f.get('password') as string) : '';
		if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return fail(400, { email, error: 'Enter a valid email address.' });
		if (password.length < 10) return fail(400, { email, error: 'Use a password of at least 10 characters.' });
		const next = safeNext(str(f, 'next'));
		const { data, error } = await locals.sb!.auth.signUp({
			email,
			password,
			// No query string here: the email template appends ?token_hash=… to this URL.
			options: { emailRedirectTo: `${url.origin}/auth/confirm` }
		});
		if (error) return fail(400, { email, error: /registered|exists/i.test(error.message) ? 'That email already has a login. Sign in instead.' : 'Could not create the login. Try again.' });
		if (data.session) redirect(303, next);
		return { sent: true, email };
	}
};
