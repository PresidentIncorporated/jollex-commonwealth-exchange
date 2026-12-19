import type { Tier } from '@jex/core';

/** Shape of `exchange_public_snapshot()`. Amounts are strings of minor units. */
export interface Snapshot {
	generated_at: string;
	cwu: { total_micro: string; reserve_micro: string; in_pools_micro: string; insurance_micro: string };
	members: Member[];
	markets: Market[];
	incidents: Incident[];
}

export interface Member {
	code: string;
	name: string;
	membership: 'hosted' | 'connected';
	tier: Tier;
	joined_at: string;
	suspension_reason: string | null;
	currency_code: string | null;
	incidents: number;
	serious_incidents: number;
}

export interface Market {
	code: string;
	name: string;
	symbol: string;
	decimals: number;
	nation_code: string;
	nation_name: string;
	tier: Tier;
	status: 'active' | 'paused';
	fee_bps: number;
	currency_reserve: string;
	cwu_reserve: string;
	starting_cwu: string;
	paid_in_cwu: string;
	opened_at: string;
}

export interface Incident {
	id: string;
	nation_code: string;
	nation_name: string;
	kind: string;
	severity: 'info' | 'warning' | 'serious';
	summary: string;
	decision: string | null;
	nation_response: string | null;
	supersedes: string | null;
	created_at: string;
}

/** A jar as the signed-in area sees it (admins also get test jars). */
export type AppMarket = Market & { is_sandbox?: boolean; paused_reason?: string | null };

/** `exchange_tickers()`: price in CWU now, 24h change (%), 24h volume and a sparkline. */
export interface Ticker {
	code: string;
	price: number;
	price_24h_ago: number;
	change_24h: number;
	volume_24h_cwu: string;
	trades_24h: number;
	spark: number[];
}

/** `jex_country(code)`: a country's console for its representatives and JEX admins. */
export interface CountryView {
	code: string;
	name: string;
	membership: 'hosted' | 'connected';
	tier: Tier;
	is_sandbox: boolean;
	suspension_reason: string | null;
	joined_at: string;
	currency: { code: string; name: string; symbol: string; decimals: number } | null;
	logo_v: number | null;
	jar: {
		status: 'active' | 'paused';
		paused_reason: string | null;
		fee_bps: number;
		currency_reserve: string;
		cwu_reserve: string;
		starting_cwu: string;
		set_currency: string;
		at_set_size: boolean;
		opened_at: string;
	} | null;
	expected_balance: string | null;
	link: {
		base_url: string;
		key_hint: string;
		status: 'unverified' | 'verified' | 'failed';
		bank_name: string | null;
		protocol: string | null;
		jex_account_number: string | null;
		last_balance: string | null;
		last_check: { name: string; ok: boolean; detail: string }[] | null;
		last_check_at: string | null;
		verified_at: string | null;
		updated_at: string;
	} | null;
	hosted_bank: { set_up: boolean; jex_account_number: string | null; jex_balance: string | null } | null;
	listing_blocker: string | null;
	keys: { id: string; label: string; prefix: string; created_at: string; revoked_at: string | null; last_used_at: string | null }[];
	statements: { reported: string; expected: string; matches: boolean; source: 'api' | 'link_check'; as_of: string; received_at: string }[];
	reps: string[];
}

/** `jex_swap_get(reference)`: one swap, for the person who made it (and JEX admins). Amounts in minor units. */
export interface SwapView {
	reference: string;
	status: 'awaiting_deposit' | 'paying' | 'paid' | 'refunding' | 'refunded' | 'expired' | 'failed';
	status_note: string | null;
	from: { code: string; name: string; decimals: number; nation: string; nation_code: string };
	to: { code: string; name: string; decimals: number; nation: string; nation_code: string };
	amount_in: string;
	quoted_out: string;
	min_out: string;
	amount_out: string | null;
	cwu: string | null;
	payout_account: string;
	expires_at: string;
	created_at: string;
	updated_at: string;
	deposit: { membership: 'hosted' | 'connected'; bank_name: string; account_number: string | null; bank_url?: string; pay_url?: string | null };
	deposits: { amount: string; from_account: string | null; status: string; note: string | null; received_at: string }[];
	payouts: { purpose: 'swap' | 'refund'; amount: string; currency: string; to_account: string; status: 'pending' | 'sent' | 'failed'; sent_at: string | null }[];
	who?: string | null;
}
