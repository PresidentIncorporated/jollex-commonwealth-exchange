// One-click connect, the return trip: the bank sends the browser back here with a one-time
// code (or error=access_denied). See $lib/server/oneClick.ts.
import { redirect } from '@sveltejs/kit';
import { CONNECT_COOKIE, connectPath, oneClickBank, redeemCode } from '$lib/server/oneClick';
import { runLinkCheck } from '$lib/server/bankLink';
import { friendly } from '$lib/server/bank';
import type { RequestHandler } from './$types';

export const GET: RequestHandler = async ({ locals, url, params, cookies }) => {
	const code = params.code.toUpperCase();
	function back(result: string, why?: string): never {
		redirect(303, `/country/${code}?connect=${result}${why ? `&why=${encodeURIComponent(why.slice(0, 200))}` : ''}#bank`);
	}

	if (!(await locals.getUser!())) redirect(303, `/signin?next=${encodeURIComponent(`/country/${code}`)}`);
	const bank = oneClickBank(code);
	if (!bank) back('failed', 'This country\'s bank doesn\'t support one-click connect.');

	const raw = cookies.get(CONNECT_COOKIE);
	cookies.delete(CONNECT_COOKIE, { path: connectPath(code) });
	let saved: { state?: string; verifier?: string } = {};
	try { saved = raw ? JSON.parse(raw) : {}; } catch { /* treated as missing */ }
	if (!saved.state || saved.state !== url.searchParams.get('state') || !saved.verifier)
		back('failed', 'This connection request has expired or was started in another browser. Start again.');

	if (url.searchParams.get('error')) back('cancelled');
	const grant = url.searchParams.get('code');
	if (!grant) back('failed', 'The bank sent no code back. Start again.');

	const r = await redeemCode(bank, grant, saved.verifier);
	if ('error' in r) back('failed', r.error);
	const key = r.key;

	const { error } = await locals.sb!.rpc('jex_country_set_link', { p_code: code, p_base_url: bank.baseUrl, p_access_key: key });
	if (error) back('failed', friendly(error.message));

	const check = await runLinkCheck(locals, code);
	if ('error' in check) back('tested', friendly(check.error));
	back(check.result.ok ? 'ok' : 'tested');
};
