/**
 * Plain forms (without `use:enhance`) are sent by the browser, so a second click used to send them twice:
 * two payments, two applications. The first click now locks the form and its button shows it's working.
 */
const sending = new Set<HTMLFormElement>();

function release(form: HTMLFormElement) {
	sending.delete(form);
	form.removeAttribute('aria-busy');
	form.querySelectorAll<HTMLButtonElement>('button[data-label]').forEach((b) => {
		b.textContent = b.dataset.label!;
		delete b.dataset.label;
		b.removeAttribute('aria-disabled');
	});
}

export function guardSubmit(e: SubmitEvent) {
	const form = e.target as HTMLFormElement;
	const method = (e.submitter as HTMLButtonElement | null)?.formMethod || form.method;
	if (e.defaultPrevented || method.toLowerCase() !== 'post' || form.target) return;
	if (sending.has(form)) return e.preventDefault();
	sending.add(form);
	form.setAttribute('aria-busy', 'true');
	// If no new page ever comes (connection lost, or loading stopped), the form can be used again.
	setTimeout(() => release(form), 30_000);
	const b = e.submitter;
	if (b instanceof HTMLButtonElement && !b.childElementCount) {
		b.dataset.label = b.textContent ?? '';
		b.textContent = 'Working…';
		// Not `disabled`: that would drop the button's own value from what is sent.
		b.setAttribute('aria-disabled', 'true');
	}
}

/** Coming back with the browser's Back button can show the old page as it was left: unlock its forms. */
export function guardReset(e: PageTransitionEvent) {
	if (e.persisted) [...sending].forEach(release);
}
