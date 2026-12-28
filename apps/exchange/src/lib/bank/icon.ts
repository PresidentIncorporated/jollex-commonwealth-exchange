import type { BankSite } from './types';

/** URL of a hosted bank's own browser-tab icon, or null when it has none (or this isn't a bank page). */
export const bankIcon = (data: { site?: Pick<BankSite, 'icon_v'>; base?: string }) =>
	data.site?.icon_v ? `${data.base ?? ''}/icon?v=${data.site.icon_v}` : null;
