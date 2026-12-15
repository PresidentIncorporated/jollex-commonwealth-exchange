import { error } from '@sveltejs/kit';
import { requireMe } from '$lib/server/site';
import { friendly } from '$lib/server/bank';
import { pollDeposits, sendPayouts } from '$lib/server/swaps';
import type { SwapView } from '$lib/types';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals, params, url, fetch, setHeaders }) => {
	await requireMe(locals, url);
	setHeaders({ 'cache-control': 'private, no-store' });
	const get = async () => {
		const { data, error: err } = await locals.sb!.rpc('jex_swap_get', { p_reference: params.ref });
		if (err) error(/no swap/.test(err.message) ? 404 : 400, friendly(err.message));
		return data as SwapView;
	};
	let swap = await get();
	// Connected banks don't tell JEX straight away, so while the page is open JEX asks them
	// (at most every 10 seconds per bank) and delivers any payout that is waiting.
	if (swap.status === 'awaiting_deposit' && swap.deposit.membership === 'connected') {
		const p = await pollDeposits(fetch, swap.from.nation_code);
		if (p.new) swap = await get();
	}
	if (swap.status === 'paying' || swap.status === 'refunding') {
		const owed = swap.payouts.filter((p) => p.status === 'pending').map((p) => p.currency);
		for (const c of new Set(owed)) await sendPayouts(fetch, c);
		if (owed.length) swap = await get();
	}
	return { swap };
};
