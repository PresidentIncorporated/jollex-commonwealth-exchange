/** Link attributes for a bank site: JEX-hosted banks open in place, outside sites in a new tab. */
export const bankLinkAttrs = (url: string) =>
	url.startsWith('/') ? {} : { target: '_blank', rel: 'noopener noreferrer' };
