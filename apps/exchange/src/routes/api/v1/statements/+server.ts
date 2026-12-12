import { bearer, dbProblem, ok, problem, rpc } from '$lib/server/api';
import type { RequestHandler } from './$types';

export const POST: RequestHandler = async ({ request, fetch }) => {
	const key = bearer(request);
	if (!key) return problem(401, 'invalid_key', 'Send your API key as: Authorization: Bearer jex_…');
	let body: { balance?: unknown; as_of?: unknown; note?: unknown };
	try {
		body = await request.json();
	} catch {
		return problem(400, 'bad_request', 'Send a JSON body like {"balance": "1250.50"}.');
	}
	const balance = typeof body.balance === 'number' ? String(body.balance) : body.balance;
	if (typeof balance !== 'string') return problem(400, 'bad_request', 'balance is required, as a string like "1250.50".');
	if (body.as_of !== undefined && (typeof body.as_of !== 'string' || isNaN(Date.parse(body.as_of))))
		return problem(400, 'bad_request', 'as_of must be an ISO 8601 time.');
	if (body.note !== undefined && typeof body.note !== 'string') return problem(400, 'bad_request', 'note must be text.');

	const r = await rpc<Record<string, unknown>>(fetch, 'jex_api_report_statement', {
		p_key: key,
		p_balance: balance,
		p_as_of: body.as_of ?? null,
		p_note: body.note ?? null
	});
	if ('error' in r) return dbProblem(r.error);
	return ok(r.data, { status: 201 });
};
