import { error, fail, redirect } from '@sveltejs/kit';
import { requireMe, siteAct } from '$lib/server/site';
import { runLinkCheck } from '$lib/server/bankLink';
import { friendly } from '$lib/server/bank';
import { loadBankSites } from '$lib/server/bankSites';
import { CONNECT_COOKIE, connectPath, newConnectRequest, oneClickBank } from '$lib/server/oneClick';
import type { CountryView } from '$lib/types';
import type { Actions, PageServerLoad } from './$types';

type Person = { id: string; email: string; you: boolean; added_at: string };
export type CountryPeople = {
	can_manage: boolean;
	can_people: boolean;
	can_lead: boolean;
	has_bank: boolean;
	reps: (Person & { lead: boolean })[];
	governors: Person[];
};

export const load: PageServerLoad = async ({ locals, url, params }) => {
	await requireMe(locals, url);
	const code = params.code.toUpperCase();
	const [{ data, error: err }, { data: people, error: pErr }, allSites] = await Promise.all([
		locals.sb!.rpc('jex_country', { p_code: code }),
		locals.sb!.rpc('jex_country_people', { p_code: code }),
		loadBankSites(locals)
	]);
	if (err) error(err.message.includes('manage') ? 403 : 400, err.message.includes('manage') ? 'You don\'t manage this country on JEX.' : err.message);
	const c = data as CountryView;
	if (pErr) error(400, pErr.message);
	const bank = c.membership === 'connected' ? oneClickBank(c.code) : null;
	const sites = c.membership === 'connected' ? allSites : {};
	return { c, people: people as CountryPeople, oneClick: bank ? { name: bank.name } : null, bankWebsite: sites[c.code] ?? null };
};

const s = (f: FormData, k: string) => String(f.get(k) ?? '').trim();

async function test(locals: App.Locals, code: string, saved = false) {
	const r = await runLinkCheck(locals, code);
	if ('error' in r) return fail(400, { form: 'link', error: friendly(r.error) });
	return {
		form: 'link',
		checks: r.result.checks,
		ok: r.result.ok
			? `${saved ? 'Saved. ' : ''}Connected: every check passed.`
			: `${saved ? 'Saved, but the' : 'The'} connection test failed. See the checks below.`,
		passed: r.result.ok
	};
}

async function people(locals: App.Locals, fn: string, args: Record<string, unknown>, ok: string) {
	const r = await siteAct(locals, fn, args);
	if (r.failure) return fail(r.failure.status, { ...r.failure.data, form: 'people' });
	return { form: 'people', ok };
}

export const actions: Actions = {
	addRep: async ({ locals, request, params }) => {
		const email = s(await request.formData(), 'email');
		return people(locals, 'jex_country_add_rep', { p_code: params.code.toUpperCase(), p_email: email }, `${email} is now a representative.`);
	},
	removeRep: async ({ locals, request, params }) => {
		const f = await request.formData();
		const r = await people(locals, 'jex_country_remove_rep', { p_code: params.code.toUpperCase(), p_user: s(f, 'id') }, 'Representative removed.');
		// Someone who stepped down can't open this page any more.
		if ('ok' in r && s(f, 'self') === '1') redirect(303, '/account');
		return r;
	},
	handOver: async ({ locals, request, params }) =>
		people(locals, 'jex_country_hand_over', { p_code: params.code.toUpperCase(), p_user: s(await request.formData(), 'id') }, 'The lead was handed over.'),
	addGovernor: async ({ locals, request, params }) => {
		const email = s(await request.formData(), 'email');
		return people(locals, 'jex_country_set_governor', { p_code: params.code.toUpperCase(), p_email: email, p_user: null, p_on: true }, `${email} is now a governor of the bank.`);
	},
	removeGovernor: async ({ locals, request, params }) =>
		people(locals, 'jex_country_set_governor', { p_code: params.code.toUpperCase(), p_email: null, p_user: s(await request.formData(), 'id'), p_on: false }, 'Governor removed.'),
	// One-click connect: off to the bank's console to authorize, back at ./connect.
	connect: async ({ locals, params, url, cookies }) => {
		if (!(await locals.getUser!())) return fail(401, { form: 'link', error: 'Your session has ended. Sign in again.' });
		const code = params.code.toUpperCase();
		const bank = oneClickBank(code);
		if (!bank) return fail(400, { form: 'link', error: 'This country\'s bank doesn\'t support one-click connect.' });
		// Only people who manage this country get this far (jex_country checks).
		const { error: err } = await locals.sb!.rpc('jex_country', { p_code: code });
		if (err) return fail(403, { form: 'link', error: friendly(err.message) });
		const req = await newConnectRequest();
		cookies.set(CONNECT_COOKIE, JSON.stringify({ state: req.state, verifier: req.verifier }), {
			path: connectPath(code),
			httpOnly: true,
			sameSite: 'lax',
			secure: url.protocol === 'https:',
			maxAge: 600
		});
		const to = new URL(bank.authorizeUrl);
		to.searchParams.set('return_to', `${url.origin}${connectPath(code)}`);
		to.searchParams.set('state', req.state);
		to.searchParams.set('code_challenge', req.challenge);
		to.searchParams.set('country', code);
		redirect(303, to.toString());
	},
	saveLink: async ({ locals, request, params }) => {
		const f = await request.formData();
		const code = params.code.toUpperCase();
		const r = await siteAct(locals, 'jex_country_set_link', { p_code: code, p_base_url: s(f, 'base_url'), p_access_key: s(f, 'access_key') });
		if (r.failure) return fail(r.failure.status, { ...r.failure.data, form: 'link' });
		return test(locals, code, true);
	},
	test: async ({ locals, params }) => {
		if (!(await locals.getUser!())) return fail(401, { form: 'link', error: 'Your session has ended. Sign in again.' });
		return test(locals, params.code.toUpperCase());
	},
	setupBank: async ({ locals, request, params }) => {
		const f = await request.formData();
		const code = params.code.toUpperCase();
		const r = await siteAct<{ new: boolean; governor: string }>(locals, 'jex_country_setup_bank', {
			p_code: code,
			p_governor_email: s(f, 'governor') || null
		});
		if (r.failure) return fail(r.failure.status, { ...r.failure.data, form: 'bank' });
		const d = r.data!;
		return {
			form: 'bank',
			ok: d.new
				? `Your bank is set up, with a starter website. ${d.governor} is its governor: sign in at the bank with the same email and password.`
				: `${d.governor} is now a governor of the bank.`
		};
	},
	setSandbox: async ({ locals, request, params }) => {
		const f = await request.formData();
		const on = s(f, 'on') === 'true';
		const r = await siteAct(locals, 'jex_admin_set_sandbox', { p_nation: params.code.toUpperCase(), p_on: on });
		if (r.failure) return fail(r.failure.status, { ...r.failure.data, form: 'sandbox' });
		return { form: 'sandbox', ok: on ? 'Marked as a test country. It is hidden from the public site and the API.' : 'This country is live. It shows on the public site and in the API.' };
	},
	setBankWebsite: async ({ locals, request, params }) => {
		const f = await request.formData();
		const r = await siteAct(locals, 'jex_country_set_bank_website', { p_code: params.code.toUpperCase(), p_url: s(f, 'bank_website') || null });
		if (r.failure) return fail(r.failure.status, { ...r.failure.data, form: 'site' });
		return { form: 'site', ok: s(f, 'bank_website') ? 'Saved. The exchange and the Members page link to it.' : 'Removed.' };
	},
	setLogo: async ({ locals, request, params }) => {
		const f = await request.formData();
		const file = f.get('logo');
		if (!(file instanceof File) || file.size === 0) return fail(400, { form: 'logo', error: 'Choose a picture first.' });
		if (file.size > 256 * 1024) return fail(400, { form: 'logo', error: 'The picture must be 256 KB or smaller.' });
		const bytes = new Uint8Array(await file.arrayBuffer());
		let bin = '';
		for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
		const r = await siteAct(locals, 'jex_country_set_logo', { p_code: params.code.toUpperCase(), p_data: btoa(bin) });
		if (r.failure) return fail(r.failure.status, { ...r.failure.data, form: 'logo' });
		return { form: 'logo', ok: 'Picture saved.' };
	},
	removeLogo: async ({ locals, params }) => {
		const r = await siteAct(locals, 'jex_country_remove_logo', { p_code: params.code.toUpperCase() });
		if (r.failure) return fail(r.failure.status, { ...r.failure.data, form: 'logo' });
		return { form: 'logo', ok: 'Picture removed.' };
	},
	issueKey: async ({ locals, request, params }) => {
		const f = await request.formData();
		const r = await siteAct<{ key: string }>(locals, 'jex_country_issue_api_key', { p_code: params.code.toUpperCase(), p_label: s(f, 'label') });
		if (r.failure) return fail(r.failure.status, { ...r.failure.data, form: 'key' });
		return { form: 'key', ok: 'Key created. Copy it now: it will not be shown again.', key: r.data.key };
	},
	revokeKey: async ({ locals, request, params }) => {
		const f = await request.formData();
		const r = await siteAct(locals, 'jex_country_revoke_api_key', { p_code: params.code.toUpperCase(), p_id: s(f, 'id') });
		if (r.failure) return fail(r.failure.status, { ...r.failure.data, form: 'keys' });
		return { form: 'keys', ok: 'Key revoked.' };
	}
};
