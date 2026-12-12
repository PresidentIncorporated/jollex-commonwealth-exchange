import { redirect } from '@sveltejs/kit';
import type { PageServerLoad } from './$types';

// Old address of an application (before the admin sub-tabs).
export const load: PageServerLoad = ({ params }) => redirect(301, `/admin/applications/${params.id}`);
