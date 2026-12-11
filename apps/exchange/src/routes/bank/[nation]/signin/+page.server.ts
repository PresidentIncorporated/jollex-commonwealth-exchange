import { fail, redirect } from '@sveltejs/kit';
import { str } from '$lib/server/bank';
import type { Actions, PageServerLoad } from './$types';

const safeNext = (base: string, next: string | null) => (next && next.startsWith(base + '/') ? next : base);

export const load: PageServerLoad = async ({ locals, url }) => {
	const base = `/bank/${locals.nation}`;
	if (await locals.getUser!()) redirect(303, safeNext(base, url.searchParams.get('next')));
	return { next: url.searchParams.get('next') ?? '', expired: url.searchParams.has('expired') };
};

export const actions: Actions = {
	default: async ({ locals, request, url }) => {
		const f = await request.formData();
		const email = str(f, 'email');
		const password = typeof f.get('password') === 'string' ? (f.get('password') as string) : '';
		if (!email || !password) return fail(400, { email, error: 'Enter your email and password.' });
		const { error } = await locals.sb!.auth.signInWithPassword({ email, password });
		if (error) {
			const msg = /confirm/i.test(error.message)
				? 'Confirm your email first: open the link we sent you.'
				: 'That email and password don\'t match a login.';
			return fail(400, { email, error: msg });
		}
		redirect(303, safeNext(`/bank/${locals.nation}`, url.searchParams.get('next') ?? str(f, 'next')));
	}
};
