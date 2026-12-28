/**
 * Someone opened a sign-out address as a page (typed it, a bookmark, a refresh). That signs them out too,
 * but never because of a link on another site or the browser loading the page ahead of time.
 */
export function meansSignOut(request: Request): boolean {
	const from = request.headers.get('sec-fetch-site');
	const ahead = request.headers.has('sec-purpose') || request.headers.has('purpose');
	return !ahead && (from === 'none' || from === 'same-origin');
}
