import { redirect } from '@sveltejs/kit';
import type { EmailOtpType } from '@supabase/supabase-js';
import { bankBase, bankHome } from '$lib/server/bank';
import type { RequestHandler } from './$types';

// Email confirmation link. Handles both the PKCE `code` and a `token_hash`.
export const GET: RequestHandler = async ({ locals, url }) => {
	const base = bankBase(locals);
	const code = url.searchParams.get('code');
	const tokenHash = url.searchParams.get('token_hash');
	const type = url.searchParams.get('type') as EmailOtpType | null;
	let ok = false;
	if (code) ok = !(await locals.sb!.auth.exchangeCodeForSession(code)).error;
	else if (tokenHash && type) ok = !(await locals.sb!.auth.verifyOtp({ token_hash: tokenHash, type })).error;
	redirect(303, ok ? bankHome(locals) : `${base}/signin`);
};
