export interface BankSite {
	nation: { code: string; name: string; sandbox: boolean; suspended: boolean };
	currency: { code: string; name: string; symbol: string; decimals: number } | null;
	theme: unknown;
	signups_open: boolean;
}

export interface BankAccount {
	id: string;
	number: string;
	kind: 'checking' | 'savings' | 'treasury' | 'issuance' | 'jex';
	status: 'open' | 'frozen' | 'closed';
	status_reason: string | null;
	balance: string;
	created_at: string;
	customer_id?: string | null;
	holder?: string;
}

export interface HistoryItem {
	id: number;
	ref: string;
	kind: string;
	amount: string;
	note: string | null;
	created_at: string;
	direction: 'in' | 'out';
	account: string;
	other_number: string;
	other_name: string;
	reversed: boolean;
}

export interface BankMe {
	staff_role: 'governor' | 'officer' | 'viewer' | null;
	customer: {
		id: string;
		full_name: string;
		status: 'pending' | 'active' | 'rejected' | 'frozen' | 'closed';
		status_note: string | null;
		national_id: string | null;
		created_at: string;
	} | null;
	accounts: BankAccount[];
	recent: HistoryItem[];
}
