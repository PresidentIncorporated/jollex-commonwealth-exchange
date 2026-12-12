import { CWU_SCALE } from './amm.ts';

/** Report card levels. A nation starts as a member; probation is a step down after warnings; suspended pauses buying entirely. */
export const TIERS = ['probation', 'member', 'trusted', 'suspended'] as const;
export type Tier = (typeof TIERS)[number];

export interface TierRule {
	label: string;
	/** How a nation reaches the level, in plain words. */
	requirement: string;
	/** Most paid-in CWU a pool may hold, in micro-units. At the cap, buying pauses. */
	tradingLimit: bigint;
	/** Share of paid-in CWU that may leave the pool per day, in basis points. */
	dailyOutflowBps: number;
}

export const TIER_RULES: Record<Tier, TierRule> = {
	probation: { label: 'Probation', requirement: 'Moved down after warnings', tradingLimit: 10_000n * CWU_SCALE, dailyOutflowBps: 200 },
	member: { label: 'Member', requirement: 'Just joined', tradingLimit: 100_000n * CWU_SCALE, dailyOutflowBps: 1_000 },
	trusted: { label: 'Trusted', requirement: '12 months, high score', tradingLimit: 1_000_000n * CWU_SCALE, dailyOutflowBps: 2_000 },
	suspended: { label: 'Suspended', requirement: 'Flagged for a serious problem', tradingLimit: 0n, dailyOutflowBps: 0 }
};

/** CWU a buyer may still put into a pool before its tier's trading limit is reached. */
export function remainingTradingRoom(tier: Tier, paidInCwu: bigint): bigint {
	const room = TIER_RULES[tier].tradingLimit - paidInCwu;
	return room > 0n ? room : 0n;
}
