import type { SupabaseClient, User } from '@supabase/supabase-js';

declare global {
	namespace App {
		interface Locals {
			/** Set on /bank/<nation>/… only: lowercase 2-letter nation code. */
			nation?: string;
			/** Prefix for that bank's links: '/bank/<code>', or '' on its own subdomain. */
			bankBase?: string;
			/** Supabase client for that nation's bank session (its own cookie). */
			sb?: SupabaseClient;
			/** The signed-in user, verified with the auth server. */
			getUser?: () => Promise<User | null>;
			/** The browser sent a login cookie. Not proof of a login (use getUser); false means surely signed out. */
			hasSession?: boolean;
			/** This request's jex_me / bank_me answer, so layouts and pages share one call. Cleared by siteAct and act. */
			me?: Promise<unknown>;
		}
	}
}

export {};
