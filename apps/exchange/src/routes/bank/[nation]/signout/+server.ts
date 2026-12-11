import { redirect } from '@sveltejs/kit';
import type { RequestHandler } from './$types';

export const POST: RequestHandler = async ({ locals }) => {
	await locals.sb!.auth.signOut({ scope: 'local' });
	redirect(303, `/bank/${locals.nation}/signin`);
};
