import { CWU_DECIMALS, TIER_RULES, type Tier } from '@jex/core';

/** Format a string or bigint of minor units with thousands separators. */
export function formatUnits(minor: string | bigint, decimals: number, maxFraction = 2): string {
	const v = typeof minor === 'bigint' ? minor : BigInt(minor);
	const neg = v < 0n;
	const abs = neg ? -v : v;
	const scale = 10n ** BigInt(decimals);
	const whole = (abs / scale).toLocaleString('en-US');
	let frac = (abs % scale).toString().padStart(decimals, '0').slice(0, maxFraction).replace(/0+$/, '');
	return (neg ? '-' : '') + whole + (frac ? '.' + frac : '');
}

export const cwu = (micro: string | bigint, maxFraction = 2) => formatUnits(micro, CWU_DECIMALS, maxFraction);

/** Price of one whole unit of a currency in CWU, as a short decimal string. */
export function priceInCwu(cwuReserveMicro: string, currencyReserveMinor: string, decimals: number): string {
	const c = Number(cwuReserveMicro) / 10 ** CWU_DECIMALS;
	const x = Number(currencyReserveMinor) / 10 ** decimals;
	if (!x) return '–';
	const p = c / x;
	return p >= 1 ? p.toLocaleString('en-US', { maximumFractionDigits: 4 }) : Number(p.toPrecision(4)).toString();
}

export const tierLabel = (t: Tier) => TIER_RULES[t]?.label ?? t;

/** A level's trading limit for people to read: "100,000", or "No limit" for Trusted. */
export const tierLimit = (t: Tier) => {
	const limit = TIER_RULES[t].tradingLimit;
	return limit === null ? 'No limit' : cwu(limit, 0);
};

export const date = (iso: string) =>
	new Date(iso).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'UTC' });

/** Date and time in UTC, the same on the server and in the browser: "15 Dec, 16:31 UTC". */
export const dateTime = (iso: string) =>
	new Date(iso).toLocaleString('en-GB', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit', timeZone: 'UTC' }) + ' UTC';
