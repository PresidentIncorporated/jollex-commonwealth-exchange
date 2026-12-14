import { error } from '@sveltejs/kit';
import type { RequestHandler } from './$types';

// A currency's picture. Test countries' pictures are only served to the people who may see them
// (the RPC decides). The type was checked from the file's bytes when it was uploaded.
export const GET: RequestHandler = async ({ locals, params, url }) => {
	const { data } = await locals.sb!.rpc('currency_logo', { p_code: params.code.toUpperCase() });
	const logo = data as { mime: string; data: string } | null;
	if (!logo?.data) error(404, 'No picture');
	const bytes = Uint8Array.from(atob(logo.data), (ch) => ch.charCodeAt(0));
	return new Response(bytes, {
		headers: {
			'content-type': logo.mime,
			'x-content-type-options': 'nosniff',
			'content-security-policy': "default-src 'none'",
			// The URL carries ?v=<updated time>, so a new picture gets a new URL.
			'cache-control': url.searchParams.has('v') ? 'private, max-age=31536000, immutable' : 'private, no-cache'
		}
	});
};
