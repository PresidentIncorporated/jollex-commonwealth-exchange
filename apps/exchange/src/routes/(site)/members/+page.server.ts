import { loadBankSites } from '$lib/server/bankSites';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals }) => ({ bankSites: await loadBankSites(locals) });
