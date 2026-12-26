import type { PageServerLoad } from './$types';

export type BankRow = {
	code: string;
	country: string;
	membership: 'hosted' | 'connected';
	is_sandbox: boolean;
	currency_code: string | null;
	currency_name: string | null;
	bank_name: string;
	url: string | null;
};

// Public, like /exchange (see (app)/+layout.server.ts).
export const load: PageServerLoad = async ({ locals }) => {
	const { data, error } = await locals.sb!.rpc('exchange_banks');
	return { banks: (data ?? []) as BankRow[], failed: !!error };
};
