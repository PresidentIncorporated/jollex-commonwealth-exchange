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
