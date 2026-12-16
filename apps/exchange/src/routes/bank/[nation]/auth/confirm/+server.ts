import { redirect } from '@sveltejs/kit';
import type { EmailOtpType } from '@supabase/supabase-js';
import { bankBase, bankHome } from '$lib/server/bank';
import { RESET_COOKIE } from '$lib/server/reset';
import type { RequestHandler } from './$types';

// Email links (sign-up confirmation and password reset). Handles both the PKCE `code` and a `token_hash`.
export const GET: RequestHandler = async ({ locals, url, cookies }) => {
	const base = bankBase(locals);
	const code = url.searchParams.get('code');
	const tokenHash = url.searchParams.get('token_hash');
	const type = url.searchParams.get('type') as EmailOtpType | null;
	let ok = false;
	if (code) ok = !(await locals.sb!.auth.exchangeCodeForSession(code)).error;
	else if (tokenHash && type) ok = !(await locals.sb!.auth.verifyOtp({ token_hash: tokenHash, type })).error;
	if (!ok) redirect(303, `${base}/signin`);
	// A PKCE link doesn't say what it was for; the cookie set by "Forgot password" does.
	if (type === 'recovery' || (code && cookies.get(RESET_COOKIE))) redirect(303, `${base}/reset`);
	redirect(303, bankHome(locals));
};
