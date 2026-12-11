import { DEFAULT_THEME, themeToCss, validateTheme, type NationTheme } from '@jex/core';
import type { BankSite } from './types';

/**
 * The theme a nation's bank uses, for BOTH the citizen bank and the central bank
 * console. A published theme is validated again here; if it fails, the default is
 * used so a bad theme can never break or disguise the page.
 */
export function bankTheme(site: BankSite): { theme: NationTheme; css: string } {
	const fallback: NationTheme = {
		...DEFAULT_THEME,
		displayName: `Bank of ${site.nation.name.replace(/\s*\(.*\)$/, '')}`,
		currencySymbol: site.currency?.symbol ?? DEFAULT_THEME.currencySymbol
	};
	const published = site.theme && typeof site.theme === 'object' ? ({ ...fallback, ...(site.theme as object) } as NationTheme) : null;
	const theme = published && validateTheme(published).length === 0 ? published : fallback;
	return { theme, css: themeToCss(theme, '.bank') };
}
