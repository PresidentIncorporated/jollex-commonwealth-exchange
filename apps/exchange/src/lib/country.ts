import type { CountryView } from './types';

/** The road to a listed currency, in order. Used on Portfolio and the country console. */
export function countrySteps(c: CountryView) {
	const bankOk = c.membership === 'hosted' ? !!c.hosted_bank?.set_up : c.link?.status === 'verified';
	const listed = !!c.jar;
	return [
		{ key: 'joined', label: 'Country registered', done: true },
		{ key: 'bank', label: c.membership === 'hosted' ? 'Set up the hosted bank' : 'Connect the central bank', done: bankOk || listed },
		{ key: 'funded', label: 'Fund JEX\'s account', done: listed || (bankOk && !c.listing_blocker) },
		{ key: 'listed', label: 'Currency listed', done: listed }
	];
}
