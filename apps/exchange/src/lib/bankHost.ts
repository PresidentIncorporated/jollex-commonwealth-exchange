/**
 * Banks live at /bank/<code> today. Once JEX has a domain for banks (env PUBLIC_BANK_DOMAIN,
 * e.g. "banks.example.org"), each bank is ALSO served at <code>.banks.example.org, with the
 * same pages at the root ("/", "/signin", "/console", …). Unset = path addresses only.
 */
export function bankFromHost(hostname: string, domain: string | undefined): string | null {
	const d = domain?.trim().toLowerCase().replace(/^\.+|\.+$/g, '');
	if (!d) return null;
	const h = hostname.toLowerCase();
	if (!h.endsWith('.' + d)) return null;
	const sub = h.slice(0, -(d.length + 1));
	return /^[a-z]{2,5}$/.test(sub) ? sub : null;
}
