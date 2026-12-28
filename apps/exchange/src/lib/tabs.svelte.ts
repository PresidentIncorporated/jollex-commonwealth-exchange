import { navigating, page } from '$app/state';

/** The address the menu should light up: where a click is taking you, or else the page you're on. */
export const menuPath = () => navigating.to?.url.pathname ?? page.url.pathname;

/** The tab being opened right now, if the click was on one of `tabs`. */
export function openingTab<T extends { href: string }>(tabs: T[]): T | undefined {
	const to = navigating.to?.url.pathname;
	return to && to !== page.url.pathname ? tabs.find((t) => t.href === to) : undefined;
}

/** onclick for menu links: a second click on a page that is already loading would start its loading over. */
export function once(e: MouseEvent) {
	const a = (e.target as Element | null)?.closest?.('a');
	if (!a || a.target || e.button || e.ctrlKey || e.metaKey || e.shiftKey || e.altKey) return;
	if (navigating.to && a.href === navigating.to.url.href) e.preventDefault();
}
