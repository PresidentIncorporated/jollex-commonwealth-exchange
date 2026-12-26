import { env } from '$env/dynamic/private';
import { dbSchema } from '$lib/server/dbSchema';
import type { Snapshot } from '$lib/types';

/**
 * Reads the public snapshot from Supabase through the read-only
 * `exchange_public_snapshot` RPC. Only the publishable key is used: tables stay
 * closed under RLS, and this function is the one public door.
 */
export async function loadSnapshot(fetchFn: typeof fetch): Promise<{ snapshot: Snapshot | null; error: string | null }> {
	const url = env.SUPABASE_URL;
	const key = env.SUPABASE_PUBLISHABLE_KEY;
	if (!url || !key) return { snapshot: null, error: 'The exchange database is not configured.' };
	try {
		const res = await fetchFn(`${url}/rest/v1/rpc/exchange_public_snapshot`, {
			method: 'POST',
			headers: { apikey: key, 'Content-Type': 'application/json', 'Content-Profile': dbSchema() },
			body: '{}',
			signal: AbortSignal.timeout(8000)
		});
		if (!res.ok) return { snapshot: null, error: `The exchange database answered with an error (${res.status}).` };
		return { snapshot: (await res.json()) as Snapshot, error: null };
	} catch {
		return { snapshot: null, error: 'The exchange database could not be reached.' };
	}
}
