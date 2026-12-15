/**
 * Constant-product currency pools (x · y = k), one per member currency, priced in CWU.
 *
 * All amounts are bigint minor units: a currency's smallest unit (its `decimals`) and
 * CWU micro-units (6 decimals). Nothing here touches the database; the SQL functions
 * must produce the same numbers.
 *
 * Safety rule 1: at most 25% of the CWU a pool starts with (`startingCwu`) can ever be paid out.
 * Sellers can take CWU that buyers paid in plus that 25% release, never more: the pool's CWU
 * never falls below `cwuFloor` (75% of the start). The release lets the first swaps happen;
 * without it a new jar could never pay anyone.
 *
 * Every jar opens 1:1: N whole units of the currency against N CWU.
 */

export const CWU_DECIMALS = 6;
export const CWU_SCALE = 10n ** 6n;
/** Only one billion Commonwealth Units will ever exist. */
export const CWU_TOTAL_SUPPLY = 1_000_000_000n * CWU_SCALE;

const BPS = 10_000n;

/** Share of a jar's starting CWU that sellers may take out, in basis points (25%). */
export const STARTING_CWU_RELEASE_BPS = 2_500n;

/** The least CWU a pool may ever hold: its starting CWU less the 25% release. */
export function cwuFloor(startingCwu: bigint): bigint {
	return startingCwu - (startingCwu * STARTING_CWU_RELEASE_BPS) / BPS;
}

export interface Pool {
	/** Member currency held by the pool, in its minor units. */
	currencyReserve: bigint;
	/** CWU held by the pool, in micro-units. Always >= cwuFloor(startingCwu). */
	cwuReserve: bigint;
	/** CWU placed in the pool from the Reserve when it opened. Only 25% of it can ever be paid out. */
	startingCwu: bigint;
	/** Swap fee in basis points (30 = 0.3%). The fee stays in the pool. */
	feeBps: number;
}

export interface SwapResult {
	/** What the trader actually pays in (less than asked when a sale is capped). */
	amountIn: bigint;
	amountOut: bigint;
	/** True when a sale was cut down to the withdrawable CWU. */
	capped: boolean;
	pool: Pool;
}

export function assertPool(p: Pool): void {
	if (p.currencyReserve <= 0n || p.cwuReserve <= 0n) throw new Error('pool reserves must be positive');
	if (p.startingCwu < 0n || p.cwuReserve < cwuFloor(p.startingCwu)) throw new Error('pool CWU is below its floor (75% of its starting CWU)');
	if (!Number.isInteger(p.feeBps) || p.feeBps < 0 || p.feeBps >= 10_000) throw new Error('fee must be 0..9999 bps');
}

/** CWU that sellers may take out: what buyers paid in plus 25% of the starting CWU. */
export function withdrawableCwu(p: Pool): bigint {
	const w = p.cwuReserve - cwuFloor(p.startingCwu);
	return w > 0n ? w : 0n;
}

/** CWU buyers have paid in beyond the starting amount (what the tier trading limit counts). */
export function paidInCwu(p: Pool): bigint {
	const v = p.cwuReserve - p.startingCwu;
	return v > 0n ? v : 0n;
}

/** Price of one whole unit of the currency, in CWU micro-units, as an exact fraction. */
export function spotPrice(p: Pool, currencyDecimals: number): { num: bigint; den: bigint } {
	return { num: p.cwuReserve * 10n ** BigInt(currencyDecimals), den: p.currencyReserve };
}

function afterFee(amount: bigint, feeBps: number): bigint {
	return (amount * (BPS - BigInt(feeBps))) / BPS;
}

/** Sell member currency into its pool for CWU. Payout is capped at the withdrawable CWU. */
export function sellCurrency(p: Pool, currencyIn: bigint): SwapResult {
	assertPool(p);
	if (currencyIn <= 0n) throw new Error('amount must be positive');
	const x = p.currencyReserve;
	const y = p.cwuReserve;
	const eff = afterFee(currencyIn, p.feeBps);
	const full = (y * eff) / (x + eff);
	const limit = withdrawableCwu(p);

	let amountIn = currencyIn;
	let amountOut = full;
	let capped = false;
	if (full > limit) {
		capped = true;
		amountOut = limit;
		if (limit === 0n) {
			amountIn = 0n;
		} else {
			// Smallest input whose after-fee amount still pays out `limit`.
			const effNeeded = ceilDiv(limit * x, y - limit);
			amountIn = ceilDiv(effNeeded * BPS, BPS - BigInt(p.feeBps));
			if (amountIn > currencyIn) amountIn = currencyIn;
		}
	}
	return {
		amountIn,
		amountOut,
		capped,
		pool: { ...p, currencyReserve: x + amountIn, cwuReserve: y - amountOut }
	};
}

/** Buy member currency from its pool with CWU. The CWU paid in becomes withdrawable. */
export function buyCurrency(p: Pool, cwuIn: bigint): SwapResult {
	assertPool(p);
	if (cwuIn <= 0n) throw new Error('amount must be positive');
	const x = p.currencyReserve;
	const y = p.cwuReserve;
	const eff = afterFee(cwuIn, p.feeBps);
	const amountOut = (x * eff) / (y + eff);
	if (amountOut <= 0n) throw new Error('amount too small');
	return {
		amountIn: cwuIn,
		amountOut,
		capped: false,
		pool: { ...p, currencyReserve: x - amountOut, cwuReserve: y + cwuIn }
	};
}

export interface RouteQuote {
	from: SwapResult;
	to: SwapResult;
	/** Member currency B the trader receives for currency A. */
	amountOut: bigint;
	capped: boolean;
}

/** A → CWU → B through two pools. The CWU leg never reaches the trader. */
export function quoteCrossSwap(fromPool: Pool, toPool: Pool, amountIn: bigint): RouteQuote {
	const from = sellCurrency(fromPool, amountIn);
	if (from.amountOut === 0n) return { from, to: { amountIn: 0n, amountOut: 0n, capped: false, pool: toPool }, amountOut: 0n, capped: true };
	const to = buyCurrency(toPool, from.amountOut);
	return { from, to, amountOut: to.amountOut, capped: from.capped };
}

function ceilDiv(a: bigint, b: bigint): bigint {
	return (a + b - 1n) / b;
}
