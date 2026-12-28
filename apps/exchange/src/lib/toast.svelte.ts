/** Short messages in the corner after something worked (shown by Toasts.svelte in the root layout). */
export type Toast = { id: number; text: string; good: boolean };
let next = 1;
export const toasts = $state<Toast[]>([]);

export function dismiss(id: number) {
	const i = toasts.findIndex((t) => t.id === id);
	if (i >= 0) toasts.splice(i, 1);
}
/** Browser only: call it from event handlers, never while rendering on the server. */
export function toast(text: string, good = true) {
	const id = next++;
	toasts.push({ id, text, good });
	setTimeout(() => dismiss(id), good ? 7000 : 12000);
}
