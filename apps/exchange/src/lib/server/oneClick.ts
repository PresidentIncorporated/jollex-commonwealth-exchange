/**
 * One-click bank connect (like "connect your domain" at a DNS provider).
 *
 * For a central bank that supports it, a country's representative clicks "Connect with …" on
 * Your country. JEX sends them to the bank's console to authorize; the bank sends them back to
 * /country/<code>/connect with a one-time code, and JEX's server swaps that code for the access
 * key at the bank (PKCE: only the server that started holds the verifier). The key never
 * appears in a URL. Other banks keep the manual form (address + key).
 *
 * Only the Jollar Central Bank supports it so far. Its console screen is /jex-link/authorize and
 * it only sends codes back to https://jex.jollaria.org (or http://localhost:5180 in dev).
 */
import { env } from '$env/dynamic/private';

export interface OneClickBank {
	name: string;
	/** Where people authorize, in the bank's console. */
	authorizeUrl: string;
	/** Where JEX's server swaps the code for the key. */
	tokenUrl: string;
	/** The bank's JEX Bank Protocol address, saved as the link's base_url. */
	baseUrl: string;
}

export function oneClickBank(code: string): OneClickBank | null {
	if (code.toUpperCase() !== 'JF') return null;
	// JCB_ORIGIN points a dev server at a local JCB (e.g. http://localhost:5174).
	const origin = (env.JCB_ORIGIN || 'https://jcb.jollaria.org').replace(/\/+$/, '');
	return {
		name: 'Jollar Central Bank',
		authorizeUrl: `${origin}/jex-link/authorize`,
		tokenUrl: `${origin}/jex/v1/connect/token`,
		baseUrl: `${origin}/jex/v1`
	};
}

export const CONNECT_COOKIE = 'jex-connect';
export const connectPath = (code: string) => `/country/${code.toUpperCase()}/connect`;

const b64url = (bytes: Uint8Array) => btoa(String.fromCharCode(...bytes)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const random = (n: number) => b64url(crypto.getRandomValues(new Uint8Array(n)));

/** A fresh state + PKCE pair. */
export async function newConnectRequest() {
	const state = random(24);
	const verifier = random(32);
	const challenge = b64url(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier))));
	return { state, verifier, challenge };
}

/** Swap the bank's one-time code for the access key. */
export async function redeemCode(bank: OneClickBank, code: string, verifier: string): Promise<{ key: string } | { error: string }> {
	try {
		const r = await fetch(bank.tokenUrl, {
			method: 'POST',
			headers: { 'content-type': 'application/json', accept: 'application/json' },
			body: JSON.stringify({ code, code_verifier: verifier }),
			signal: AbortSignal.timeout(10_000)
		});
		const j = (await r.json().catch(() => null)) as { access_key?: unknown; error?: { message?: string } } | null;
		if (!r.ok || typeof j?.access_key !== 'string') return { error: j?.error?.message ?? `The bank answered ${r.status}.` };
		return { key: j.access_key };
	} catch {
		return { error: `${bank.name} couldn't be reached. Try again in a minute.` };
	}
}
