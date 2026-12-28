export interface BankSite {
	nation: { code: string; name: string; sandbox: boolean; suspended: boolean };
	currency: { code: string; name: string; symbol: string; decimals: number } | null;
	theme: unknown;
	/** Version of the bank's own browser-tab icon (null = the JEX icon). */
	icon_v: number | null;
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
		/** How others see this customer's name on payments: "First L." (initial, default) or full. */
		name_display?: 'initial' | 'full';
	} | null;
	accounts: BankAccount[];
	recent: HistoryItem[];
}

/** A debit card (number hidden except when its owner asks to see it). */
export interface BankCard {
	id: string;
	last4: string;
	number: string | null;
	name_on_card: string;
	expires: string;
	status: 'active' | 'frozen' | 'cancelled';
	frozen_by: 'customer' | 'bank' | null;
	status_reason: string | null;
	created_at: string;
	account_id: string;
	account: string;
	customer_id?: string;
	customer?: string;
}

export type RequestKind = 'open_account' | 'close_account' | 'card';
export type RequestStatus = 'pending' | 'approved' | 'declined' | 'withdrawn';

export interface BankRequest {
	id: string;
	kind: RequestKind;
	account_kind: 'checking' | 'savings' | null;
	account: string | null;
	note: string | null;
	status: RequestStatus;
	decision_note: string | null;
	result: { account?: string; card?: string } | null;
	created_at: string;
	decided_at: string | null;
}

export interface BankFlag {
	id: string;
	ref: string;
	amount: string;
	reason: string;
	status: 'open' | 'resolved' | 'withdrawn';
	resolution: string | null;
	created_at: string;
	decided_at: string | null;
}

/** What the console's Requests and Monitoring pages work through. */
export interface Queues {
	requests: {
		id: string;
		kind: RequestKind;
		account_kind: 'checking' | 'savings' | null;
		account: string | null;
		account_id: string | null;
		balance: string | null;
		note: string | null;
		created_at: string;
		customer_id: string;
		customer: string;
		cards: number;
	}[];
	flags: {
		id: string;
		reason: string;
		created_at: string;
		customer_id: string;
		customer: string;
		ref: string;
		amount: string;
		kind: string;
		note: string | null;
		paid_at: string;
		from_number: string;
		to_number: string;
		from_name: string;
		to_name: string;
		reversed: boolean;
	}[];
	alerts: {
		id: string;
		rule: 'large_payment' | 'daily_count' | 'daily_volume';
		detail: string;
		created_at: string;
		account: string;
		account_id: string;
		account_status: string;
		customer_id: string | null;
		customer: string | null;
		ref: string | null;
	}[];
	monitor: { large_payment: number | null; daily_count: number | null; daily_volume: number | null; updated_at: string } | null;
	recent: { what: 'request' | 'report'; kind: string; status: string; customer: string; note: string | null; at: string }[];
}

export interface Insights {
	queues: { requests: number; flags: number; alerts: number };
	cards: number;
	week: { count: number; volume: string };
	movers: { account: string; customer_id: string; holder: string; in: string; out: string; moved: string }[];
	largest: { account: string; customer_id: string; holder: string; kind: string; balance: string }[];
	frozen: { account: string; customer_id: string; holder: string; reason: string | null }[];
}
