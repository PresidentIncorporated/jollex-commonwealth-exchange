import { error } from '@sveltejs/kit';
import { siteContent } from '$lib/bank/site';
import type { PageLoad } from './$types';

export const load: PageLoad = async ({ parent, params }) => {
	const { site } = await parent();
	const page = siteContent(site).pages.find((p) => p.slug === params.slug);
	if (!page) error(404, 'There is no page at this address.');
	return { page };
};
