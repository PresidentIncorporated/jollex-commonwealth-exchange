import { fail, redirect } from '@sveltejs/kit';
import { bankBase, bankHome, str } from '$lib/server/bank';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals }) => {
	if (await locals.getUser!()) redirect(303, bankHome(locals));
};

export const actions: Actions = {
	default: async ({ locals, request, url }) => {
		const f = await request.formData();
		const email = str(f, 'email');
		const password = typeof f.get('password') === 'string' ? (f.get('password') as string) : '';
		if (!email) return fail(400, { email, error: 'Enter your email.' });
		if (password.length < 10) return fail(400, { email, error: 'Use a password of at least 10 characters.' });
		if (password !== f.get('password2')) return fail(400, { email, error: 'The two passwords are different.' });
		const base = bankBase(locals);
		const { data, error } = await locals.sb!.auth.signUp({
			email,
			password,
			options: { emailRedirectTo: `${url.origin}${base}/auth/confirm` }
		});
		if (error) return fail(400, { email, error: error.message });
		if (data.session) redirect(303, bankHome(locals));
		return { sent: true, email };
	}
};
