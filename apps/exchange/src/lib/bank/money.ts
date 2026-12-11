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
