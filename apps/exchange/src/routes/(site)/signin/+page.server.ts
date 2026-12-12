import { fail, redirect } from '@sveltejs/kit';
import { str } from '$lib/server/bank';
import { safeNext } from '$lib/server/site';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url }) => {
	if (await locals.getUser!()) redirect(303, safeNext(url.searchParams.get('next')));
	return { next: url.searchParams.get('next') ?? '' };
};

export const actions: Actions = {
	default: async ({ locals, request }) => {
		const f = await request.formData();
		const email = str(f, 'email');
		const password = typeof f.get('password') === 'string' ? (f.get('password') as string) : '';
		if (!email || !password) return fail(400, { email, error: 'Enter your email and password.' });
		const { error } = await locals.sb!.auth.signInWithPassword({ email, password });
		if (error) {
			const msg = /confirm/i.test(error.message)
				? 'Confirm your email first: open the link we sent you.'
				: "That email and password don't match a login.";
			return fail(400, { email, error: msg });
		}
		redirect(303, safeNext(str(f, 'next')));
	}
};
