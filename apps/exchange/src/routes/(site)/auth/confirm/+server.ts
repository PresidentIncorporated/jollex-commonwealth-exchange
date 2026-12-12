import { redirect } from '@sveltejs/kit';
import type { EmailOtpType } from '@supabase/supabase-js';
import { safeNext } from '$lib/server/site';
import type { RequestHandler } from './$types';

// Email confirmation link for the JEX site login. Handles a PKCE `code` or a `token_hash`.
export const GET: RequestHandler = async ({ locals, url }) => {
	const code = url.searchParams.get('code');
	const tokenHash = url.searchParams.get('token_hash');
	const type = url.searchParams.get('type') as EmailOtpType | null;
	let ok = false;
	if (code) ok = !(await locals.sb!.auth.exchangeCodeForSession(code)).error;
	else if (tokenHash && type) ok = !(await locals.sb!.auth.verifyOtp({ token_hash: tokenHash, type })).error;
	redirect(303, ok ? safeNext(url.searchParams.get('next')) : '/signin');
};
