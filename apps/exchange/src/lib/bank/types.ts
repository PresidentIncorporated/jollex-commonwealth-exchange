export interface BankSite {
	nation: { code: string; name: string; sandbox: boolean; suspended: boolean };
	currency: { code: string; name: string; symbol: string; decimals: number } | null;
	theme: unknown;
	signups_open: boolean;
	/** The bank has its system accounts (a representative or JEX set it up). */
	set_up: boolean;
	/** The bank's public website, as published by its governors (null before the first one). */
	content: SiteContent | null;
	content_version: number | null;
	content_updated_at: string | null;
	/** The currency's jar on JEX (minor units), if it's listed and open. */
	rate: { currency_reserve: string; cwu_reserve: string } | null;
}

/** A bank's public website. Text only; checked by bank._site_clean in the database. */
export interface SiteContent {
	hero: { title: string; text: string };
	notice: { text: string; tone: 'info' | 'warn' };
	sections: { title: string; body: string }[];
	pages: { slug: string; title: string; body: string; in_menu: boolean }[];
	contact: { email: string; phone: string; address: string; hours: string };
	show_rate: boolean;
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
