import { error, redirect } from '@sveltejs/kit';
import { bankBase, friendly } from '$lib/server/bank';
import { plain } from '$lib/bank/money';
import type { RequestHandler } from './$types';

interface Statement {
	account: { number: string; kind: string; balance: string };
	holder: string;
	opening: string;
	transfers: { ref: string; kind: string; created_at: string; note: string | null; direction: 'in' | 'out'; amount: string; other_number: string; other_name: string }[];
}

const DATE = /^\d{4}-\d{2}-\d{2}$/;

// Spreadsheet apps run cells that start with = + - @ as formulas; quote and defuse every text cell.
const cell = (v: string) => {
	const s = /^[=+\-@\t\r]/.test(v) ? `'${v}` : v;
	return `"${s.replace(/"/g, '""')}"`;
};

/** An account statement as a CSV file, for a date range (both days included). */
export const GET: RequestHandler = async ({ locals, params, url }) => {
	const base = bankBase(locals);
	if (!(await locals.getUser!())) redirect(303, `${base}/signin?next=${encodeURIComponent(`${base}/accounts/${params.id}`)}`);
	const from = url.searchParams.get('from') ?? '';
	const to = url.searchParams.get('to') ?? '';
	if (!DATE.test(from) || !DATE.test(to)) error(400, 'Choose a start and end date.');

	const [{ data: site }, { data, error: err }] = await Promise.all([
		locals.sb!.rpc('bank_site', { p_nation: locals.nation }),
		locals.sb!.rpc('bank_statement', { p_nation: locals.nation, p_account: params.id, p_from: from, p_to: to })
	]);
	if (err) error(400, friendly(err.message));
	const s = data as Statement;
	const dec: number = (site as { currency: { decimals: number } | null })?.currency?.decimals ?? 2;
	const code: string = (site as { currency: { code: string } | null })?.currency?.code ?? '';

	let bal = BigInt(s.opening);
	const lines = [
		['Date', 'Reference', 'Description', 'Other account', 'Note', `Money in (${code})`, `Money out (${code})`, `Balance (${code})`].map(cell).join(','),
		[from, '', 'Opening balance', '', '', '', '', plain(bal, dec)].map(cell).join(',')
	];
	for (const x of s.transfers) {
		const amt = BigInt(x.amount);
		bal += x.direction === 'in' ? amt : -amt;
		lines.push(
			[
				x.created_at.slice(0, 19).replace('T', ' '),
				x.ref,
				x.other_name,
				x.other_number,
				x.note ?? '',
				x.direction === 'in' ? plain(amt, dec) : '',
				x.direction === 'out' ? plain(amt, dec) : '',
				plain(bal, dec)
			]
				.map(cell)
				.join(',')
		);
	}
	lines.push([to, '', 'Closing balance', '', '', '', '', plain(bal, dec)].map(cell).join(','));

	return new Response('﻿' + lines.join('\r\n') + '\r\n', {
		headers: {
			'content-type': 'text/csv; charset=utf-8',
			'content-disposition': `attachment; filename="statement-${s.account.number}-${from}-to-${to}.csv"`,
			'cache-control': 'private, no-store'
		}
	});
};
