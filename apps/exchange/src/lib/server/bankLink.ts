/**
 * Connection test for a connected member's bank (JEX Bank Protocol, jex-bank/2).
 *
 * Every connected bank must serve these endpoints under the base address it gives its country
 * (docs/api.md, "Bank protocol"):
 *   GET  {base}/info              → { protocol: 'jex-bank/2', bank_name, currency: { code, decimals }, jex_account_number,
 *                                     pay_url? }  (optional: a page where customers approve a swap payment in one click;
 *                                     JEX opens {pay_url}?to=<JEX account>&amount=<decimal>&reference=<JEX ref>)
 *   GET  {base}/jex-account       → { number, balance: "123.45", currency, as_of, open, frozen }
 *   GET  {base}/accounts/{number} → { exists, can_receive }
 *   POST {base}/transfers         { to_account, amount, reference, dry_run: true } → { dry_run: true, would_succeed, reason }
 *                                 { ..., dry_run: false, idempotency_key } → { id, status: 'completed' } (a real payout, see swaps.ts)
 *   GET  {base}/deposits?since=   → { deposits: [{ id, amount, from_account, reference, received_at }] }  (v2)
 * JEX authenticates with `Authorization: Bearer <access key>` issued by the bank. A jex-bank/1
 * bank can pass the test, but its currency can't be listed: swaps need v2.
 *
 * The test runs here on the server, never in the browser, so the bank's key is never sent to
 * anyone's browser. Results are stored with jex_link_record_check, which needs both the
 * signed-in person's session (they must manage the country) and JEX_SERVER_SECRET, so nobody
 * can call it directly and claim a bank holds money it doesn't.
 */
import { lookup } from 'node:dns/promises';
import { isIP } from 'node:net';
import { dev } from '$app/environment';
import { env } from '$env/dynamic/private';

export const PROTOCOL = 'jex-bank/2';
const PROTOCOLS = ['jex-bank/1', 'jex-bank/2'];
const TIMEOUT_MS = 8000;
const MAX_BYTES = 64 * 1024;

export type Check = { name: string; ok: boolean; detail: string };
export type CheckResult = {
	ok: boolean;
	checks: Check[];
	bank_name: string | null;
	protocol: string | null;
	jex_account_number: string | null;
	balance: string | null;
	pay_url: string | null;
};

// "1000000.00" → "1,000,000.00" for people to read.
const groupDigits = (d: string) => d.replace(/^(-?\d+)/, (m) => m.replace(/\B(?=(\d{3})+(?!\d))/g, ','));

function privateAddress(ip: string): boolean {
	if (isIP(ip) === 6) {
		const v = ip.toLowerCase();
		if (v === '::1' || v === '::' || v.startsWith('fc') || v.startsWith('fd') || v.startsWith('fe80')) return true;
		const mapped = /^::ffff:(\d+\.\d+\.\d+\.\d+)$/.exec(v);
		return mapped ? privateAddress(mapped[1]) : false;
	}
	const [a, b] = ip.split('.').map(Number);
	return a === 10 || a === 127 || a === 0 || (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) ||
		(a === 192 && b === 168) || (a === 100 && b >= 64 && b <= 127) || a >= 224;
}

/** Refuse addresses that would make JEX's server call into a private network. Local dev may use http://localhost. */
export async function checkTarget(base: string): Promise<string | null> {
	let u: URL;
	try { u = new URL(base); } catch { return 'The bank address is not a valid URL.'; }
	if (dev) return u.protocol === 'http:' || u.protocol === 'https:' ? null : 'The bank address must start with https://.';
	if (u.protocol !== 'https:') return 'The bank address must start with https://.';
	if (u.username || u.password) return 'The bank address must not contain a user name or password.';
	const host = u.hostname.replace(/^\[|\]$/g, '');
	if (isIP(host)) return 'Use the bank\'s domain name, not an IP address.';
	if (/(^|\.)(localhost|local|internal|lan|home)$/i.test(host)) return 'That address is not on the public internet.';
	try {
		const addrs = await lookup(host, { all: true });
		if (!addrs.length || addrs.some((a) => privateAddress(a.address))) return 'That address is not on the public internet.';
	} catch {
		return `JEX could not find ${host}.`;
	}
	return null;
}

async function readCapped(res: Response): Promise<string> {
	const reader = res.body?.getReader();
	if (!reader) return '';
	const chunks: Uint8Array[] = [];
	let size = 0;
	for (;;) {
		const { done, value } = await reader.read();
		if (done) break;
		size += value.byteLength;
		if (size > MAX_BYTES) { await reader.cancel(); throw new Error('the reply was too large'); }
		chunks.push(value);
	}
	const all = new Uint8Array(size);
	let at = 0;
	for (const c of chunks) { all.set(c, at); at += c.byteLength; }
	return new TextDecoder().decode(all);
}

export async function call(base: string, key: string, path: string, body?: unknown): Promise<{ status: number; json: any }> {
	const res = await fetch(base + path, {
		method: body === undefined ? 'GET' : 'POST',
		headers: { authorization: `Bearer ${key}`, accept: 'application/json', ...(body === undefined ? {} : { 'content-type': 'application/json' }) },
		body: body === undefined ? undefined : JSON.stringify(body),
		redirect: 'manual',
		signal: AbortSignal.timeout(TIMEOUT_MS)
	});
	if (res.status >= 300 && res.status < 400) throw new Error(`the bank redirected (${res.status}); give JEX the final address`);
	const text = await readCapped(res);
	let json: any = null;
	try { json = text ? JSON.parse(text) : null; } catch { throw new Error(`the reply was not JSON (HTTP ${res.status})`); }
	return { status: res.status, json };
}

export const errMsg = (e: unknown) =>
	e instanceof Error ? (e.name === 'TimeoutError' ? 'the bank did not answer within 8 seconds' : e.message) : 'the request failed';
export const bankError = (r: { status: number; json: any }) =>
	`HTTP ${r.status}${r.json?.error?.message ? `: ${String(r.json.error.message).slice(0, 160)}` : ''}`;
const DEC = /^-?\d{1,30}(\.\d{1,8})?$/;

/** The bank's one-click payment page, if it gave a usable one (https only, except http in local dev). */
function payUrl(v: unknown): string | null {
	if (typeof v !== 'string' || v.length > 300) return null;
	try {
		const u = new URL(v);
		if (u.protocol !== 'https:' && !(dev && u.protocol === 'http:')) return null;
		if (u.username || u.password || u.search || u.hash) return null;
		return u.toString();
	} catch {
		return null;
	}
}

/** Runs the four protocol checks against a bank. Never throws. */
export async function testBank(base: string, key: string, currency: string, decimals: number): Promise<CheckResult> {
	base = base.replace(/\/+$/, '');
	const out: CheckResult = { ok: false, checks: [], bank_name: null, protocol: null, jex_account_number: null, balance: null, pay_url: null };
	const add = (name: string, ok: boolean, detail: string) => { out.checks.push({ name, ok, detail }); return ok; };

	const blocked = await checkTarget(base);
	if (blocked) { add('Bank address', false, blocked); return out; }

	// 1. Who are you?
	try {
		const r = await call(base, key, '/info');
		const j = r.json;
		if (r.status !== 200) { add('Bank info', false, bankError(r)); return out; }
		out.protocol = typeof j?.protocol === 'string' ? j.protocol.slice(0, 40) : null;
		out.bank_name = typeof j?.bank_name === 'string' ? j.bank_name.slice(0, 120) : null;
		out.jex_account_number = typeof j?.jex_account_number === 'string' ? j.jex_account_number.slice(0, 60) : null;
		if (!out.protocol || !PROTOCOLS.includes(out.protocol)) { add('Bank info', false, `the bank speaks "${out.protocol ?? 'nothing'}", JEX needs "${PROTOCOL}"`); return out; }
		if (j?.currency?.code !== currency) { add('Bank info', false, `the bank's currency is ${j?.currency?.code ?? 'missing'}, but this country's is ${currency}`); return out; }
		if (j?.currency?.decimals !== decimals) { add('Bank info', false, `the bank uses ${j?.currency?.decimals} decimal places, JEX has ${decimals} for ${currency}`); return out; }
		if (!out.jex_account_number) { add('Bank info', false, 'the bank did not say which account JEX holds there'); return out; }
		out.pay_url = payUrl(j?.pay_url);
		add('Bank info', true, `${out.bank_name ?? 'The bank'} speaks ${PROTOCOL} in ${currency}`);
	} catch (e) { add('Bank info', false, errMsg(e)); return out; }

	// 2. JEX's own account and its balance.
	try {
		const r = await call(base, key, '/jex-account');
		const j = r.json;
		if (r.status !== 200) { add('JEX account', false, bankError(r)); return out; }
		if (j?.number !== out.jex_account_number) { add('JEX account', false, 'the account number does not match /info'); return out; }
		if (typeof j?.balance !== 'string' || !DEC.test(j.balance)) { add('JEX account', false, 'the balance is missing or not a decimal string'); return out; }
		if (j?.currency !== currency) { add('JEX account', false, `the account is in ${j?.currency}, not ${currency}`); return out; }
		if (j?.open === false) { add('JEX account', false, 'the account is closed'); return out; }
		if (j?.frozen) { add('JEX account', false, 'the bank has frozen JEX\'s account'); return out; }
		out.balance = j.balance;
		add('JEX account', true, `${j.number} holds ${groupDigits(j.balance)} ${currency}`);
	} catch (e) { add('JEX account', false, errMsg(e)); return out; }

	// 3. Account look-up.
	try {
		const r = await call(base, key, `/accounts/${encodeURIComponent(out.jex_account_number!)}`);
		if (r.status !== 200 || typeof r.json?.exists !== 'boolean' || typeof r.json?.can_receive !== 'boolean') {
			add('Account look-up', false, r.status !== 200 ? bankError(r) : 'the reply needs exists and can_receive (true/false)'); return out;
		}
		if (!r.json.exists) { add('Account look-up', false, 'the bank says JEX\'s own account does not exist'); return out; }
		add('Account look-up', true, 'the bank answers account checks');
	} catch (e) { add('Account look-up', false, errMsg(e)); return out; }

	// 4. Transfers: a dry run only. Nothing moves.
	try {
		const r = await call(base, key, '/transfers', { to_account: out.jex_account_number, amount: (1 / 10 ** decimals).toFixed(decimals), reference: 'JEX connection test', dry_run: true });
		if (r.status !== 200 || r.json?.dry_run !== true || typeof r.json?.would_succeed !== 'boolean') {
			add('Transfers (dry run)', false, r.status !== 200 ? bankError(r) : 'the reply needs dry_run: true and would_succeed (true/false)'); return out;
		}
		add('Transfers (dry run)', true, 'the bank checks transfers without moving money');
	} catch (e) { add('Transfers (dry run)', false, errMsg(e)); return out; }

	// 5. Deposits (v2): the list JEX reads to see money people paid in for swaps.
	if (out.protocol === 'jex-bank/2') {
		try {
			const since = new Date(Date.now() - 3600_000).toISOString();
			const r = await call(base, key, `/deposits?since=${encodeURIComponent(since)}`);
			if (r.status !== 200 || !Array.isArray(r.json?.deposits)) {
				add('Deposits', false, r.status !== 200 ? bankError(r) : 'the reply needs a deposits list'); return out;
			}
			add('Deposits', true, `the bank lists payments into JEX's account (${r.json.deposits.length} in the last hour)`);
		} catch (e) { add('Deposits', false, errMsg(e)); return out; }
	} else {
		add('Swaps', true, `jex-bank/1 passes, but swaps need jex-bank/2, so ${currency} can't be listed until the bank upgrades`);
	}

	add('One-click payment', true, out.pay_url
		? `customers approve swap payments at ${out.pay_url}`
		: 'not offered, so customers pay for swaps by hand (optional pay_url in /info)');
	out.ok = true;
	return out;
}

/** Test the country's saved link and store the result. Returns the result or an error message. */
export async function runLinkCheck(locals: App.Locals, code: string): Promise<{ result: CheckResult } | { error: string }> {
	const secret = env.JEX_SERVER_SECRET;
	if (!secret) return { error: 'Connection tests are not set up on this server (JEX_SERVER_SECRET is missing).' };
	const link = await locals.sb!.rpc('jex_link_for_check', { p_secret: secret, p_code: code });
	if (link.error) return { error: link.error.message };
	const l = link.data as { base_url: string; access_key: string; currency: string; decimals: number };
	const result = await testBank(l.base_url, l.access_key, l.currency, l.decimals);
	const rec = await locals.sb!.rpc('jex_link_record_check', { p_secret: secret, p_code: code, p_result: result });
	if (rec.error) return { error: rec.error.message };
	return { result };
}
