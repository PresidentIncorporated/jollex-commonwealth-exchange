import { redirect } from '@sveltejs/kit';
import type { PageServerLoad } from './$types';

// Exchange admin is split into sub-tabs under /admin now.
export const load: PageServerLoad = () => redirect(301, '/admin');
