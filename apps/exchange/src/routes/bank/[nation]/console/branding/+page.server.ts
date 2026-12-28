import { fail } from '@sveltejs/kit';
import { act } from '$lib/server/bank';
import { consoleActions } from '$lib/server/consoleActions';
import type { Actions } from './$types';

export const actions: Actions = {
	publish: consoleActions.publish,
	setIcon: async ({ locals, request }) => {
		const file = (await request.formData()).get('icon');
		if (!(file instanceof File) || file.size === 0) return fail(400, { error: 'Choose a picture first.' });
		if (file.size > 256 * 1024) return fail(400, { error: 'The icon must be 256 KB or smaller.' });
		let bin = '';
		for (const b of new Uint8Array(await file.arrayBuffer())) bin += String.fromCharCode(b);
		const r = await act(locals, 'cb_set_icon', { p_data: btoa(bin) });
		return r.failure ?? { message: 'Icon saved. Your bank\'s browser tabs show it now.' };
	},
	removeIcon: async ({ locals }) => {
		const r = await act(locals, 'cb_set_icon', { p_data: null });
		return r.failure ?? { message: 'Icon removed. Your bank shows the JEX icon again.' };
	}
};
