import { error } from '@sveltejs/kit';
import { rpc } from '$lib/server/bank';
import type { RequestHandler } from './$types';

// The bank's browser-tab icon. Its type was checked from the file's bytes when it was uploaded.
export const GET: RequestHandler = async ({ locals, url }) => {
	if (!locals.sb) error(404, 'No icon');
	const icon = await rpc<{ mime: string; data: string } | null>(locals, 'bank_icon', {});
	if (!icon?.data) error(404, 'No icon');
	const bytes = Uint8Array.from(atob(icon.data), (ch) => ch.charCodeAt(0));
	return new Response(bytes, {
		headers: {
			'content-type': icon.mime,
			'x-content-type-options': 'nosniff',
			'content-security-policy': "default-src 'none'",
			// The URL carries ?v=<updated time>, so a new icon gets a new URL.
			'cache-control': url.searchParams.has('v') ? 'private, max-age=31536000, immutable' : 'private, no-cache'
		}
	});
};
