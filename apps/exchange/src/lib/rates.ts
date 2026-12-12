import type { Market } from './types';

/** Mid price of one unit of the market's currency, in CWU (fees ignored). */
export function priceInCwuNumber(m: Pick<Market, 'cwu_reserve' | 'currency_reserve' | 'decimals'>): number {
	const cur = Number(m.currency_reserve) / 10 ** m.decimals;
	return cur > 0 ? Number(m.cwu_reserve) / 1e6 / cur : 0;
}

/** How many units of `to` one unit of `from` buys at mid prices (through CWU). */
export function crossRate(from: Market, to: Market): number {
	const b = priceInCwuNumber(to);
	return b > 0 ? priceInCwuNumber(from) / b : 0;
}

/** A rate with about 4 significant figures, never in scientific notation. */
export function fmtRate(x: number): string {
	if (!isFinite(x) || x === 0) return '–';
	const digits = Math.max(0, 3 - Math.floor(Math.log10(Math.abs(x))));
	return x.toLocaleString('en-GB', { maximumFractionDigits: Math.min(digits, 8), minimumFractionDigits: 0 });
}
