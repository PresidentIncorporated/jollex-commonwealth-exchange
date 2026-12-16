import { fail, redirect } from '@sveltejs/kit';
import { bankBase, bankHome } from '$lib/server/bank';
import { RESET_COOKIE } from '$lib/server/reset';
import type { Actions, PageServerLoad } from './$types';

// Reached from the emailed link (via /auth/confirm, which signs the person in).
export const load: PageServerLoad = async ({ locals }) => {
	const user = await locals.getUser!();
	if (!user) redirect(303, `${bankBase(locals)}/forgot`);
	return { email: user.email ?? '' };
};

export const actions: Actions = {
	default: async ({ locals, request, cookies }) => {
		if (!(await locals.getUser!())) return fail(401, { error: 'The link has expired. Ask for a new one.' });
		const f = await request.formData();
		const password = typeof f.get('password') === 'string' ? (f.get('password') as string) : '';
		if (password.length < 10) return fail(400, { error: 'Use a password of at least 10 characters.' });
		if (password !== f.get('password2')) return fail(400, { error: 'The two passwords are different.' });
		const { error } = await locals.sb!.auth.updateUser({ password });
		if (error) {
			const same = /different from the old|same/i.test(error.message);
			return fail(400, { error: same ? 'Choose a password you haven\'t used before.' : 'That didn\'t work. Ask for a new link and try again.' });
		}
		cookies.delete(RESET_COOKIE, { path: bankBase(locals) || '/' });
		redirect(303, bankHome(locals));
	}
};
