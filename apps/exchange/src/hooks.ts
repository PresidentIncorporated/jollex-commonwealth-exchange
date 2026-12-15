import type { Reroute } from '@sveltejs/kit';
import { env } from '$env/dynamic/public';
import { bankFromHost } from '$lib/bankHost';

// On a bank's own subdomain (xa.<PUBLIC_BANK_DOMAIN>/signin), use the /bank/xa/… pages.
export const reroute: Reroute = ({ url }) => {
	const code = bankFromHost(url.hostname, env.PUBLIC_BANK_DOMAIN);
	if (!code) return;
	return `/bank/${code}${url.pathname === '/' ? '' : url.pathname}`;
};
