import { devLoginHandler } from '$lib/server/devLogin';

// Dev-only test account switcher (404 everywhere else). See $lib/server/devLogin.ts.
export const POST = devLoginHandler;
