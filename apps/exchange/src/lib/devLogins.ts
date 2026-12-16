/** Test logins from supabase/seed.sql (test database only). Shown by the dev-only account switcher. */
export const TEST_PASSWORD = 'sandbox-pass-1';

export const DEV_LOGINS: { email: string; who: string }[] = [
	{ email: 'admin@jex.test', who: 'JEX admin' },
	{ email: 'alice@aurelia.test', who: 'Aurelia (XA) customer' },
	{ email: 'governor@aurelia.test', who: 'Aurelia (XA) governor' },
	{ email: 'bob@aurelia.test', who: 'Borealis (XB) governor' },
	{ email: 'rep@nordmark.test', who: 'Nordmark rep · Caledon (XC) governor' }
];
