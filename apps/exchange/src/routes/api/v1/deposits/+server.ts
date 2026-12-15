import { bearer, dbProblem, ok, problem, rpc } from '$lib/server/api';
import { sendPayouts } from '$lib/server/swaps';
import type { RequestHandler } from './$types';

/**
 * POST /api/v1/deposits (key): a central bank tells JEX that money reached JEX's account there.
 * Body: { id, amount: "100.00", from_account, reference, received_at? }. `id` is the bank's own
 * transaction id; sending the same one twice is harmless. Payments without a JEX reference
 * (JEX-XXXX-XXXX) in `reference` are ignored. JEX then runs the swap and sends any payout.
 */
export const POST: RequestHandler = async ({ request, fetch }) => {
	const key = bearer(request);
	if (!key) return problem(401, 'invalid_key', 'Send your API key as: Authorization: Bearer jex_…');
	let b: Record<string, unknown>;
	try {
		b = await request.json();
	} catch {
		return problem(400, 'bad_request', 'Send a JSON body like {"id": "TX-1", "amount": "100.00", "from_account": "…", "reference": "JEX-7KQ2-91AD"}.');
	}
	const text = (v: unknown, max: number) => (typeof v === 'string' || typeof v === 'number' ? String(v).slice(0, max) : null);
	const id = text(b.id, 120);
	const amount = text(b.amount, 40);
	if (!id) return problem(400, 'bad_request', 'id (your transaction id) is required.');
	if (!amount) return problem(400, 'bad_request', 'amount is required, as a string like "100.00".');
	if (b.received_at !== undefined && (typeof b.received_at !== 'string' || isNaN(Date.parse(b.received_at))))
		return problem(400, 'bad_request', 'received_at must be an ISO 8601 time.');

	const r = await rpc<{ ignored: boolean; duplicate?: boolean; status?: string; note?: string | null }>(fetch, 'jex_api_deposit', {
		p_key: key,
		p_id: id,
		p_amount: amount,
		p_from: text(b.from_account, 60),
		p_reference: text(b.reference, 200),
		p_received_at: b.received_at ?? null
	});
	if ('error' in r) return dbProblem(r.error);
	// Deliver whatever this deposit set off (a payout at another bank, or a refund).
	if (!r.data.ignored && !r.data.duplicate) await sendPayouts(fetch);
	return ok(r.data, { status: r.data.ignored || r.data.duplicate ? 200 : 201 });
};
