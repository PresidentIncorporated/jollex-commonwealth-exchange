/**
 * International account addresses: NATION-BANK-NUMBER-CHECK, e.g. XA-CB-0000123456-42.
 *
 * NATION: 2–5 letters, BANK: 2–4 letters/digits, NUMBER: 6–16 digits, CHECK: 2 digits.
 * Check digits use the IBAN method (ISO 7064 mod 97-10): letters become 10–35, the
 * check is 98 − (value × 100 mod 97). A single wrong character or two swapped
 * neighbours always fails the check.
 */

const PATTERN = /^([A-Z]{2,5})-([A-Z0-9]{2,4})-(\d{6,16})-(\d{2})$/;

function toDigits(s: string): string {
	let out = '';
	for (const ch of s) {
		const c = ch.charCodeAt(0);
		out += c >= 65 && c <= 90 ? String(c - 55) : ch;
	}
	return out;
}

function mod97(digits: string): number {
	let r = 0;
	for (const d of digits) r = (r * 10 + (d.charCodeAt(0) - 48)) % 97;
	return r;
}

export function checkDigits(nation: string, bank: string, number: string): string {
	const r = mod97(toDigits(nation + bank + number) + '00');
	return String(98 - r).padStart(2, '0');
}

export function formatAddress(nation: string, bank: string, number: string): string {
	const n = nation.toUpperCase();
	const b = bank.toUpperCase();
	const addr = `${n}-${b}-${number}-${checkDigits(n, b, number)}`;
	if (!PATTERN.test(addr)) throw new Error('invalid address parts');
	return addr;
}

export interface ParsedAddress {
	nation: string;
	bank: string;
	number: string;
}

/** Returns the parts when the address is well-formed and its check digits match; otherwise null. */
export function parseAddress(input: string): ParsedAddress | null {
	const m = PATTERN.exec(input.trim().toUpperCase().replace(/\s+/g, ''));
	if (!m) return null;
	const [, nation, bank, number, check] = m;
	return checkDigits(nation, bank, number) === check ? { nation, bank, number } : null;
}
