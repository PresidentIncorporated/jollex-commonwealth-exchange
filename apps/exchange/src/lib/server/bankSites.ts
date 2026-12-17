/** Each member's bank on the web: { XA: '/bank/xa', JF: 'https://bank.jollaria.org' } (exchange_bank_sites). */
export async function loadBankSites(locals: App.Locals): Promise<Record<string, string>> {
	const { data, error } = await locals.sb!.rpc('exchange_bank_sites');
	return error || !data ? {} : (data as Record<string, string>);
}
