import { redirect } from '@sveltejs/kit';
import { bankHome } from '$lib/server/bank';
import { meansSignOut } from '$lib/server/signout';
import type { RequestHandler } from './$types';

export const POST: RequestHandler = async ({ locals }) => {
	await locals.sb!.auth.signOut({ scope: 'local' });
	redirect(303, bankHome(locals));
};

export const GET: RequestHandler = async ({ locals, request, setHeaders }) => {
	setHeaders({ 'cache-control': 'no-store' });
	if (meansSignOut(request)) await locals.sb!.auth.signOut({ scope: 'local' });
	redirect(303, bankHome(locals));
};
