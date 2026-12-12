import { ok } from '$lib/server/api';
import type { RequestHandler } from './$types';

export const GET: RequestHandler = () =>
	ok(
		{
			name: 'JEX API',
			version: 'v1',
			docs: '/developers',
			endpoints: {
				'GET /api/v1/rates': 'Every open jar and the exchange rates between currencies. No key needed.',
				'GET /api/v1/quote?from=XXX&to=YYY&amount=100': 'What a swap would pay right now. No key needed.',
				'GET /api/v1/nation': "Your country's profile, jar and JEX's account at your bank. Needs an API key.",
				'POST /api/v1/statements': "Report what JEX's account at your bank holds. Needs an API key."
			}
		},
		{ cache: 'public, max-age=3600' }
	);
