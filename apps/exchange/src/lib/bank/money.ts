import { formatMoney, type NationTheme } from '@jex/core';

export function money(theme: NationTheme, minor: string | bigint | null | undefined, decimals: number): string {
	if (minor === null || minor === undefined || minor === '') return '–';
	return formatMoney(theme, typeof minor === 'bigint' ? minor : BigInt(minor), decimals);
}

export const ACCOUNT_KIND: Record<string, string> = {
	checking: 'Checking',
	savings: 'Savings',
	treasury: 'Treasury',
	issuance: 'Money issued',
	jex: 'JEX settlement'
};

export const when = (iso: string, locale = 'en-GB') =>
	new Date(iso).toLocaleString(locale, { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' });

export const day = (iso: string, locale = 'en-GB') =>
	new Date(iso).toLocaleDateString(locale, { day: 'numeric', month: 'short', year: 'numeric' });

/** Minor units as a plain decimal string ("12345", 2 → "123.45"), for CSV files and form fields. */
export function plain(minor: string | number | bigint | null | undefined, decimals: number): string {
	if (minor === null || minor === undefined || minor === '') return '';
	const v = BigInt(minor);
	const neg = v < 0n;
	const s = (neg ? -v : v).toString().padStart(decimals + 1, '0');
	const whole = decimals ? s.slice(0, -decimals) : s;
	const frac = decimals ? s.slice(-decimals).replace(/0+$/, '') : '';
	return (neg ? '-' : '') + whole + (frac ? '.' + frac : '');
}

/** What a customer asked the central bank for, in words. */
export function requestLabel(r: { kind: string; account_kind?: string | null; account?: string | null }): string {
	if (r.kind === 'open_account') return `New ${r.account_kind === 'savings' ? 'savings' : 'checking'} account`;
	if (r.kind === 'close_account') return `Close account ${r.account ?? ''}`.trim();
	return `Debit card for ${r.account ?? 'an account'}`;
}

/** A card number in groups of four. */
export const cardNumber = (n: string) => n.replace(/(\d{4})(?=\d)/g, '$1 ');
