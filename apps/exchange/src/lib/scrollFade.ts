/**
 * For a row that scrolls sideways (tab bars on a phone): marks the element with
 * data-fade="right", "left" or "both" while there is more to see that way, so CSS
 * can fade that edge (see .fade-x in app.css) instead of cutting a tab off mid-word.
 */
export function scrollFade(node: HTMLElement) {
	const update = () => {
		const max = node.scrollWidth - node.clientWidth;
		const left = node.scrollLeft > 2;
		const right = node.scrollLeft < max - 2;
		if (left && right) node.dataset.fade = 'both';
		else if (left) node.dataset.fade = 'left';
		else if (right) node.dataset.fade = 'right';
		else delete node.dataset.fade;
	};
	// Start with the current tab in view.
	node.querySelector<HTMLElement>('[aria-current="page"]')?.scrollIntoView({ block: 'nearest', inline: 'nearest' });
	update();
	node.addEventListener('scroll', update, { passive: true });
	const ro = new ResizeObserver(update);
	ro.observe(node);
	return {
		destroy() {
			node.removeEventListener('scroll', update);
			ro.disconnect();
		}
	};
}
