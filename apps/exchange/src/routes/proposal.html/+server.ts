import { redirect } from '@sveltejs/kit';

// The proposal's content now lives on the site's own pages.
export const GET = () => redirect(301, '/');
