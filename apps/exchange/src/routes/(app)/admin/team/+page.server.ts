import { adminRpc, requireAdmin, run, s } from '$lib/server/admin';
import type { AdminLevel } from '$lib/adminLevel';
import type { Actions, PageServerLoad } from './$types';

export type TeamMember = { id: string; email: string; level: AdminLevel; added_at: string; you: boolean };

export const load: PageServerLoad = async ({ locals, url }) => {
	await requireAdmin(locals, url);
	return { team: await adminRpc<TeamMember[]>(locals, 'jex_admin_team') };
};

export const actions: Actions = {
	set: async ({ locals, request }) => {
		const f = await request.formData();
		const email = s(f, 'email');
		return run(locals, 'team', 'jex_admin_team_set', { p_email: email, p_level: s(f, 'level') }, `Saved ${email}.`);
	},
	remove: async ({ locals, request }) => {
		const email = s(await request.formData(), 'email');
		return run(locals, 'team', 'jex_admin_team_set', { p_email: email, p_level: null }, `${email} is off the JEX team.`);
	}
};
