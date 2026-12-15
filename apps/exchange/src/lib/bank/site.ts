import type { BankSite, SiteContent } from './types';

/** Limits, the same as bank._site_clean in the database. */
export const SITE_LIMITS = {
	heroTitle: 100,
	heroText: 500,
	notice: 280,
	sections: 8,
	sectionTitle: 80,
	sectionBody: 3000,
	pages: 8,
	pageTitle: 60,
	pageBody: 10000,
	email: 120,
	phone: 40,
	address: 300,
	hours: 200
} as const;

/** Page addresses the bank itself uses. */
export const RESERVED_SLUGS = ['console', 'signin', 'signup', 'signout', 'auth', 'accounts', 'send', 'p'];

export function emptySite(): SiteContent {
	return {
		hero: { title: '', text: '' },
		notice: { text: '', tone: 'info' },
		sections: [],
		pages: [],
		contact: { email: '', phone: '', address: '', hours: '' },
		show_rate: true
	};
}

/** The site's content with every field present, whatever was stored. */
export function siteContent(site: BankSite): SiteContent {
	const c = site.content;
	const e = emptySite();
	if (!c) return e;
	return {
		hero: { ...e.hero, ...c.hero },
		notice: { ...e.notice, ...c.notice },
		sections: c.sections ?? [],
		pages: c.pages ?? [],
		contact: { ...e.contact, ...c.contact },
		show_rate: c.show_rate ?? true
	};
}

/** Turns a page title into an address, e.g. "Fees & charges" → "fees-charges". */
export function slugify(title: string): string {
	return title
		.toLowerCase()
		.normalize('NFKD')
		.replace(/[̀-ͯ]/g, '')
		.replace(/[^a-z0-9]+/g, '-')
		.replace(/^-+|-+$/g, '')
		.slice(0, 40)
		.replace(/-+$/, '');
}

export type Block = { kind: 'p'; lines: string[] } | { kind: 'ul'; items: string[] } | { kind: 'h'; text: string };

/**
 * Plain text to blocks, for drawing without HTML: a blank line starts a new paragraph,
 * lines starting with "- " or "* " are a list, and a line starting with "## " is a heading.
 */
export function blocks(text: string): Block[] {
	const out: Block[] = [];
	for (const chunk of text.replace(/\r/g, '').split(/\n\s*\n/)) {
		const lines = chunk.split('\n').map((l) => l.trim()).filter(Boolean);
		let para: string[] = [];
		let list: string[] = [];
		const flush = () => {
			if (para.length) out.push({ kind: 'p', lines: para });
			if (list.length) out.push({ kind: 'ul', items: list });
			para = [];
			list = [];
		};
		for (const l of lines) {
			if (/^##\s+/.test(l)) {
				flush();
				out.push({ kind: 'h', text: l.replace(/^##\s+/, '') });
			} else if (/^[-*]\s+/.test(l)) {
				if (para.length) {
					out.push({ kind: 'p', lines: para });
					para = [];
				}
				list.push(l.replace(/^[-*]\s+/, ''));
			} else {
				if (list.length) {
					out.push({ kind: 'ul', items: list });
					list = [];
				}
				para.push(l);
			}
		}
		flush();
	}
	return out;
}

/** "1 AUR = 0.9871 CWU" from the jar sizes (minor units), or null. */
export function rateLine(site: BankSite): string | null {
	if (!site.rate || !site.currency) return null;
	const cur = Number(site.rate.currency_reserve) / 10 ** site.currency.decimals;
	const cwu = Number(site.rate.cwu_reserve) / 1e6;
	if (!(cur > 0) || !(cwu > 0)) return null;
	const r = cwu / cur;
	return `1 ${site.currency.code} = ${r.toLocaleString('en-GB', { maximumSignificantDigits: 5 })} CWU`;
}
