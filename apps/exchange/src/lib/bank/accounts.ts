import { label, type NationTheme } from '@jex/core';

type Acct = { kind: string; number: string };

/** "Checking" or "Savings", in the bank's own words. */
export const kindLabel = (t: NationTheme, kind: string) =>
	kind === 'savings' ? label(t, 'savings', 'Savings') : label(t, 'checking', 'Checking');

/** Last four digits of an account number ("XB-CB-7810676580-55" → "8055"). */
export const lastFour = (number: string) => number.replace(/\D/g, '').slice(-4);

/**
 * What to call an account. With more than one account the name says which one:
 * "Checking ••8055". With only one it's just "Checking".
 */
export function accountName(t: NationTheme, a: Acct, all: readonly Acct[] = []): string {
	const k = kindLabel(t, a.kind);
	return all.length > 1 ? `${k} ••${lastFour(a.number)}` : k;
}
