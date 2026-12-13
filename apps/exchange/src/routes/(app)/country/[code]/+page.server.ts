import { error, fail } from '@sveltejs/kit';
import { requireMe, siteAct } from '$lib/server/site';
import { runLinkCheck } from '$lib/server/bankLink';
import { friendly } from '$lib/server/bank';
import type { CountryView } from '$lib/types';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url, params }) => {
	await requireMe(locals, url);
	const { data, error: err } = await locals.sb!.rpc('jex_country', { p_code: params.code.toUpperCase() });
	if (err) error(err.message.includes('manage') ? 403 : 400, err.message.includes('manage') ? 'You don\'t manage this country on JEX.' : err.message);
	return { c: data as CountryView };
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

export const actions: Actions = {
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
	setSandbox: async ({ locals, request, params }) => {
		const f = await request.formData();
		const on = s(f, 'on') === 'true';
		const r = await siteAct(locals, 'jex_admin_set_sandbox', { p_nation: params.code.toUpperCase(), p_on: on });
		if (r.failure) return fail(r.failure.status, { ...r.failure.data, form: 'sandbox' });
		return { form: 'sandbox', ok: on ? 'Marked as a test country. It is hidden from the public site and the API.' : 'This country is live. It shows on the public site and in the API.' };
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
