import { adminRpc, requireAdmin, run, s, type Exchange, type Link } from '$lib/server/admin';
import type { Actions, PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, url }) => {
	await requireAdmin(locals, url);
	const [exchange, links, locks] = await Promise.all([
		adminRpc<Exchange>(locals, 'jex_admin_exchange'),
		adminRpc<Link[]>(locals, 'jex_admin_links'),
		adminRpc<Record<string, { currency_locked: string | null; bank_set_up: boolean }>>(locals, 'jex_admin_nation_locks')
	]);
	return { exchange, links, locks };
};

export const actions: Actions = {
	addNation: async ({ locals, request }) => {
		const f = await request.formData();
		const p = {
			code: s(f, 'code'),
			name: s(f, 'name'),
			membership: s(f, 'membership'),
			tier: s(f, 'tier') || 'member',
			currency_code: s(f, 'currency_code'),
			currency_name: s(f, 'currency_name'),
			symbol: s(f, 'symbol'),
			decimals: Number(s(f, 'decimals') || 2),
			rep_email: s(f, 'rep_email') || null,
			is_sandbox: f.get('is_sandbox') === 'on'
		};
		return run(locals, 'nation', 'jex_admin_add_nation', { p }, `Added ${p.name}. ${p.membership === 'connected' ? 'Its representative can now connect its central bank under Your country.' : 'Its representative can now set up its bank under Your country (or set it up here).'}`);
	},
	editNation: async ({ locals, request }) => {
		const f = await request.formData();
		const code = s(f, 'nation');
		const p = {
			name: s(f, 'name'),
			membership: s(f, 'membership'),
			currency_code: s(f, 'currency_code'),
			currency_name: s(f, 'currency_name'),
			symbol: s(f, 'symbol'),
			decimals: Number(s(f, 'decimals'))
		};
		return run(locals, 'edit', 'jex_admin_edit_nation', { p_code: code, p }, `Saved ${p.name}. If its bank is connected, run its connection test again so JEX checks the new details.`);
	},
	setTier: async ({ locals, request }) => {
		const f = await request.formData();
		return run(locals, 'tier', 'jex_admin_set_tier', { p_nation: s(f, 'nation'), p_tier: s(f, 'tier'), p_reason: s(f, 'reason') || null }, 'Saved.');
	},
	setupBank: async ({ locals, request }) => {
		const f = await request.formData();
		return run(locals, 'bank', 'jex_setup_hosted_bank', { p_nation: s(f, 'nation'), p_governor_email: s(f, 'governor') }, `The bank is set up. It's at /bank/${s(f, 'nation').toLowerCase()}.`);
	},
	setSandbox: async ({ locals, request }) => {
		const f = await request.formData();
		const on = s(f, 'on') === 'true';
		const code = s(f, 'nation');
		return run(locals, 'sandbox', 'jex_admin_set_sandbox', { p_nation: code, p_on: on }, on ? `${code} is now a test country. It's hidden from the public site and the API.` : `${code} is now live. It shows on the public site and in the API.`);
	},
	remove: async ({ locals, request }) => {
		const f = await request.formData();
		const code = s(f, 'nation');
		return run(locals, 'remove', 'jex_admin_remove_country', { p_code: code, p_confirm: s(f, 'confirm') },
			`${code.toUpperCase()} and everything it had are removed. Its CWU went back to the Reserve.`);
	},
	setRep: async ({ locals, request }) => {
		const f = await request.formData();
		const on = s(f, 'on') !== 'false';
		return run(locals, 'rep', 'jex_admin_set_rep', { p_code: s(f, 'nation'), p_email: s(f, 'email'), p_on: on }, on ? 'Representative added.' : 'Representative removed.');
	}
};
