export const STATUS_LABEL: Record<string, string> = {
	submitted: 'Sent, waiting for review',
	reviewing: 'Being reviewed',
	approved: 'Approved',
	declined: 'Declined',
	withdrawn: 'Withdrawn'
};
export const BANK_MODE_LABEL: Record<string, string> = {
	hosted: 'Hosted (use JEX banking software)',
	connected: 'Connected (plug in our own bank)',
	undecided: 'Not sure yet'
};
export const day = (iso: string | null | undefined) =>
	iso ? new Date(iso).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' }) : '';
