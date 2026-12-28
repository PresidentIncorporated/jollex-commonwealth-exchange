import { error, redirect } from '@sveltejs/kit';
import { bankBase, bankMe, rpc } from '$lib/server/bank';
import type { Insights } from '$lib/bank/types';
import type { LayoutServerLoad } from './$types';

export interface Overview {
	role: 'governor' | 'officer' | 'viewer';
	customers: Record<string, number> | null;
	open_accounts: number;
	money_supply: string | null;
	treasury: { number: string; balance: string } | null;
	customer_money: string;
	day: { count: number; volume: string };
	pending: { id: string; full_name: string; created_at: string }[];
}

export const load: LayoutServerLoad = async ({ locals, url }) => {
	// Not parent(): that would load the whole bank again on every click.
	const queues = Promise.all([rpc<Overview>(locals, 'cb_overview', {}), rpc<Insights>(locals, 'cb_insights', {})]);
	queues.catch(() => {}); // people who aren't staff get the messages below instead
	const [user, me] = await Promise.all([locals.getUser!(), bankMe(locals)]);
	if (!user) redirect(303, `${bankBase(locals)}/signin?next=${encodeURIComponent(url.pathname)}`);
	if (!me?.staff_role) error(403, 'This page is for central bank staff.');
	const [overview, insights] = await queues;
	return { overview, insights };
};
