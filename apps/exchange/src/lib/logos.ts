/** URL of a currency's picture, or null when it has none. `logos` maps code → version. */
export const logoUrl = (logos: Record<string, number> | undefined, code: string | null | undefined) =>
	code && logos?.[code] ? `/logo/${code}?v=${logos[code]}` : null;
