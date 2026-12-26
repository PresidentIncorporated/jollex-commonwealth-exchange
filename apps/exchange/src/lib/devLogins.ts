/**
 * Test logins (shared test database only; full list with balances: `pnpm nas:logins` in
 * jollarian-federation). Shown by the dev-only account switcher; the first nine get Alt+Shift+1…9.
 */
export const TEST_PASSWORD = 'sandbox-pass-1';

export const DEV_LOGINS: { email: string; who: string }[] = [
	{ email: 'esp@jcb.test', who: 'ESP: admin of everything · JCB account' },
	{ email: 'admin@jex.test', who: 'JEX director' },
	{ email: 'alice@aurelia.test', who: 'Aurelia (XA) customer · 2,488 AUR' },
	{ email: 'governor@aurelia.test', who: 'Aurelia (XA) governor' },
	{ email: 'bob@aurelia.test', who: 'Borealis (XB) governor' },
	{ email: 'rep@nordmark.test', who: 'Nordmark rep · Caledon (XC) governor' },
	{ email: 'manager@jex.test', who: 'JEX manager' },
	{ email: 'reviewer@jex.test', who: 'JEX reviewer' },
	{ email: 'viewer@jex.test', who: 'JEX viewer' },
	{ email: 'maintainer@jex.test', who: 'JEX status page only' },
	{ email: 'officer@aurelia.test', who: 'Aurelia bank officer' },
	{ email: 'viewer@aurelia.test', who: 'Aurelia bank viewer' },
	{ email: 'zoe@aurelia.test', who: 'Aurelia customer · 150,000 AUR' },
	{ email: 'pending@aurelia.test', who: 'Aurelia application waiting' },
	{ email: 'frozen@aurelia.test', who: 'Aurelia customer, frozen' },
	{ email: 'carol@caledon.test', who: 'Caledon (XC) customer · 9,000 CAL' },
	{ email: 'rich@jollaria.test', who: 'Jollarian · 2.5M at the JCB' },
	{ email: 'casey@jollaria.test', who: 'Jollarian · 1,250 at the JCB' },
	{ email: 'broke@jollaria.test', who: 'Jollarian · 3 at the JCB' },
	{ email: 'frozen@jollaria.test', who: 'Jollarian, JCB account frozen' },
	{ email: 'new@jollaria.test', who: 'Jollarian, no bank account' }
];
