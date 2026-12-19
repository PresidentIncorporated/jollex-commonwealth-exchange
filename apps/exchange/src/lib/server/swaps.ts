/**
 * Swaps: the parts that talk to connected banks (jex-bank/2). Hosted banks need none of this:
 * their deposits and payouts happen inside the database (migration 20261215170245_swaps.sql).
 *
 *  - pollDeposits: ask a bank which payments reached JEX's account (GET {bank}/deposits) and
 *    hand the ones with a JEX reference to the database, which books them and runs the swap.
 *  - sendPayouts: pay out what the database says is owed (POST {bank}/transfers, dry_run false).
 *    Each payout has a one-time id (idempotency_key), so asking twice never pays twice.
 *  - checkPayoutAccount: before a swap is made, ask the receiving bank if the account can take money.
 *
 * Runs only on the server, with JEX_SERVER_SECRET; the database refuses these calls without it.
 * Nothing here throws: problems come back as messages.
 */
import { env } from '$env/dynamic/private';
import { rpc, unitsToString } from './api';
import { bankError, call, checkTarget, errMsg } from './bankLink';

const secret = () => env.JEX_SERVER_SECRET ?? '';

type PollBank = { code: string; base_url: string; access_key: string; currency: string; decimals: number; since: string };
type Payout = {
	id: string;
	to_account: string;
	amount_minor: string;
	decimals: number;
	currency: string;
	purpose: 'swap' | 'refund';
	reference: string | null;
	attempts: number;
	base_url: string;
	access_key: string;
};

const str = (v: unknown, max: number) => (typeof v === 'string' || typeof v === 'number' ? String(v).slice(0, max) : null);

/** New deposits from connected banks (one country, or every bank that is due). */
export async function pollDeposits(fetchFn: typeof fetch, code?: string, force = false) {
	const out = { banks: 0, new: 0, errors: [] as string[] };
	const s = secret();
	if (!s) return { ...out, errors: ['JEX_SERVER_SECRET is missing'] };
	const due = await rpc<PollBank[]>(fetchFn, 'jex_server_banks_to_poll', { p_secret: s, p_code: code ?? null, p_force: force });
	if ('error' in due) return { ...out, errors: [due.error] };
	for (const b of due.data) {
		out.banks++;
		const base = b.base_url.replace(/\/+$/, '');
		const blocked = await checkTarget(base);
		if (blocked) { out.errors.push(`${b.code}: ${blocked}`); continue; }
		try {
			const r = await call(base, b.access_key, `/deposits?since=${encodeURIComponent(b.since)}`);
			if (r.status !== 200 || !Array.isArray(r.json?.deposits)) { out.errors.push(`${b.code}: ${bankError(r)}`); continue; }
			const items = (r.json.deposits as any[]).slice(0, 500).map((d) => ({
				id: str(d?.id, 120),
				amount: str(d?.amount, 40),
				from_account: str(d?.from_account, 60),
				reference: str(d?.reference, 200) ?? '',
				received_at: str(d?.received_at, 40)
			})).filter((d) => d.id && d.amount);
			const rec = await rpc<{ new: number }>(fetchFn, 'jex_server_record_deposits', { p_secret: s, p_code: b.code, p_items: items });
			if ('error' in rec) out.errors.push(`${b.code}: ${rec.error}`);
			else out.new += rec.data.new;
		} catch (e) {
			out.errors.push(`${b.code}: ${errMsg(e)}`);
		}
	}
	return out;
}

/** Pay out what's owed at connected banks (one currency, or all). */
export async function sendPayouts(fetchFn: typeof fetch, currency?: string) {
	const out = { sent: 0, failed: 0, waiting: 0, errors: [] as string[] };
	const s = secret();
	if (!s) return { ...out, errors: ['JEX_SERVER_SECRET is missing'] };
	const list = await rpc<Payout[]>(fetchFn, 'jex_server_pending_payouts', { p_secret: s, p_currency: currency ?? null });
	if ('error' in list) return { ...out, errors: [list.error] };
	for (const p of list.data) {
		let result: { ok: boolean; tx?: string; error?: string; final?: boolean };
		const base = p.base_url.replace(/\/+$/, '');
		const blocked = await checkTarget(base);
		if (blocked) {
			result = { ok: false, error: blocked, final: false };
		} else {
			try {
				const r = await call(base, p.access_key, '/transfers', {
					to_account: p.to_account,
					amount: unitsToString(BigInt(p.amount_minor), p.decimals),
					reference: `JEX ${p.purpose === 'swap' ? 'swap' : 'refund'} ${p.reference ?? ''}`.trim(),
					idempotency_key: p.id,
					dry_run: false
				});
				if ((r.status === 200 || r.status === 201) && r.json?.status === 'completed' && r.json?.id)
					result = { ok: true, tx: String(r.json.id).slice(0, 120) };
				// The bank looked at it and said no (wrong account, closed, ...): a person has to sort it out.
				else if (r.status === 400 || r.status === 422) result = { ok: false, error: bankError(r), final: true };
				// Anything else (bank down, key problem, timeout): try again later with the same id.
				else result = { ok: false, error: bankError(r), final: false };
			} catch (e) {
				result = { ok: false, error: errMsg(e), final: false };
			}
		}
		const saved = await rpc(fetchFn, 'jex_server_payout_result', {
			p_secret: s, p_id: p.id, p_ok: result.ok, p_bank_tx: result.tx ?? null, p_error: result.error ?? null, p_final: result.final ?? false
		});
		if ('error' in saved) out.errors.push(`${p.currency} payout: ${saved.error}`);
		if (result.ok) out.sent++;
		else if (result.final) out.failed++;
		else { out.waiting++; out.errors.push(`${p.currency} payout to ${p.to_account}: ${result.error}`); }
	}
	return out;
}

/** Both, for every bank: the daily sweep and the admin button. */
export async function sweep(fetchFn: typeof fetch) {
	const deposits = await pollDeposits(fetchFn, undefined, true);
	const payouts = await sendPayouts(fetchFn);
	return { deposits, payouts };
}

export type AccountCheck = {
	/** true: the account can take the payout; false: it can't (message says why); null: couldn't check. */
	ok: boolean | null;
	message: string;
};

/** Can this account at the receiving bank take a payout? Asked while the swap form is filled in and again on Start. */
export async function checkPayoutAccount(fetchFn: typeof fetch, currency: string, account: string): Promise<AccountCheck> {
	const s = secret();
	if (!s) return { ok: null, message: 'Swaps are not set up on this server.' };
	const acct = account.replace(/\s/g, '').toUpperCase();
	if (!/^[A-Z0-9-]{3,60}$/.test(acct)) return { ok: false, message: 'That doesn\'t look like an account number (letters, digits and dashes only).' };
	const bank = await rpc<{ membership: string; base_url: string | null; access_key: string | null; protocol: string | null; nation: string }>(
		fetchFn, 'jex_server_bank_for', { p_secret: s, p_currency: currency });
	if ('error' in bank) return { ok: null, message: bank.error };
	const b = bank.data;
	const where = `${b.nation}'s bank`;
	if (b.membership === 'hosted') {
		const h = await rpc<{ exists: boolean; can_receive: boolean; kind: string | null; status: string | null }>(
			fetchFn, 'jex_server_hosted_account', { p_secret: s, p_currency: currency, p_account: acct });
		if ('error' in h) return { ok: null, message: `The account couldn't be checked: ${h.error}` };
		if (!h.data.exists) return { ok: false, message: `There's no account ${acct} at ${where}. Copy the number from your account page there.` };
		if (!h.data.can_receive) return { ok: false, message: `Account ${acct} at ${where} can't receive money (${h.data.status !== 'open' ? h.data.status : 'not a checking or savings account'}).` };
		return { ok: true, message: `Account found at ${where}. It can receive ${currency}.` };
	}
	if (!b.base_url || !b.access_key || b.protocol !== 'jex-bank/2') return { ok: null, message: `${where} isn't ready for swaps yet.` };
	const base = b.base_url.replace(/\/+$/, '');
	const blocked = await checkTarget(base);
	if (blocked) return { ok: null, message: `JEX can't reach ${where} right now.` };
	try {
		const r = await call(base, b.access_key, `/accounts/${encodeURIComponent(acct)}`);
		if (r.status === 400) return { ok: false, message: `${where} says ${acct} isn't an account number.` };
		if (r.status !== 200) return { ok: null, message: `${where} didn't answer the account check (${bankError(r)}).` };
		if (!r.json?.exists) return { ok: false, message: `There's no account ${acct} at ${where}. Copy the number from your account page there.` };
		if (!r.json?.can_receive) return { ok: false, message: `Account ${acct} at ${where} can't receive money (it may be frozen or closed).` };
		return { ok: true, message: `Account found at ${where}. It can receive ${currency}.` };
	} catch (e) {
		return { ok: null, message: `${where} didn't answer the account check: ${errMsg(e)}.` };
	}
}
