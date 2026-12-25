/** JEX team levels, lowest first. The database enforces them (`_jex_require`); this only drives the pages. */
export const ADMIN_LEVELS = ['viewer', 'reviewer', 'manager', 'director'] as const;
export type AdminLevel = (typeof ADMIN_LEVELS)[number];

export const LEVEL_INFO: Record<AdminLevel, { label: string; can: string }> = {
	viewer: { label: 'Viewer', can: 'Sees every admin page. Changes nothing.' },
	reviewer: { label: 'Reviewer', can: 'Also decides membership applications and can pause a jar.' },
	manager: { label: 'Manager', can: 'Also runs countries: their details, people, levels, live or test, bank connections and API keys. Reopens jars and retries payouts.' },
	director: { label: 'Director', can: 'Everything: jar money, sending money to a different account, removing countries, and the JEX team.' }
};

export const hasLevel = (mine: AdminLevel | null | undefined, need: AdminLevel) =>
	!!mine && ADMIN_LEVELS.indexOf(mine) >= ADMIN_LEVELS.indexOf(need);
