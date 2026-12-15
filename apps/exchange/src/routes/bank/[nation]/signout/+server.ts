import { redirect } from '@sveltejs/kit';
import { bankHome } from '$lib/server/bank';
import type { RequestHandler } from './$types';

export const POST: RequestHandler = async ({ locals }) => {
	await locals.sb!.auth.signOut({ scope: 'local' });
	redirect(303, bankHome(locals));
};
