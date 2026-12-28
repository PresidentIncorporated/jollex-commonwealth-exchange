<script lang="ts">
	import { goto } from '$app/navigation';
	import { formatUnits } from '$lib/format';

	let { data } = $props();

	const KINDS: Record<string, string> = {
		genesis: 'Genesis',
		pool_open: 'Jar opened',
		swap: 'Swap',
		deal: 'Deal',
		transfer_in: 'Money in',
		transfer_out: 'Money out',
		fee: 'Fee',
		bond: 'Bond',
		reversal: 'Reversal',
		adjustment: 'Adjustment'
	};
	const ACTIONS: Record<string, string> = {
		country_added: 'Added country',
		country_removed: 'Removed test country',
		level_changed: 'Changed level',
		made_live: 'Made live',
		marked_test: 'Marked as test',
		jar_opened: 'Opened jar',
		jar_resized: 'Changed jar size',
		jar_fee_changed: 'Changed jar fee',
		jar_restored: 'Restored jar',
		jar_paused: 'Paused jar',
		jar_reopened: 'Reopened jar',
		rep_added: 'Added representative',
		lead_handed_over: 'Handed over the lead',
		admin_added: 'Added to the JEX team',
		admin_level_changed: 'Changed a JEX team level',
		admin_removed: 'Removed from the JEX team',
		bank_governor_added: 'Added bank governor',
		bank_governor_removed: 'Removed bank governor',
		country_edited: 'Edited country',
		rep_removed: 'Removed representative',
		payout_retried: 'Retried payout',
		deposit_returned: 'Returned deposit'
	};
	const ACCOUNT_KINDS: Record<string, string> = {
		cwu_reserve: 'Reserve',
		pool: 'Jar',
		member_bank: 'At member bank',
		escrow: 'Waiting to move',
		custody: 'Custody',
		fees: 'Set aside for JEX',
		bond: 'Bond',
		insurance: 'Insurance'
	};

	const when = (iso: string) =>
		new Date(iso).toLocaleString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit', timeZone: 'UTC' }) + ' UTC';
	const amt = (minor: string, dec: number) => {
		const neg = minor.startsWith('-');
		return (neg ? '−' : '+') + formatUnits(neg ? minor.slice(1) : minor, dec, dec);
	};
	const bal = (minor: string, dec: number) => (minor.startsWith('-') ? '−' + formatUnits(minor.slice(1), dec, dec) : formatUnits(minor, dec, dec));

	const href = (view: string, extra: Record<string, string> = {}) => {
		const q = new URLSearchParams({ view, ...extra });
		return `/admin/ledger?${q}`;
	};
	let currency = $state('');
	let kind = $state('');
	$effect(() => {
		if (data.view === 'entries') {
			currency = data.currency ?? '';
			kind = data.kind ?? '';
		}
	});
	function filter() {
		const q: Record<string, string> = {};
		if (currency) q.currency = currency;
		if (kind) q.kind = kind;
		goto(href('entries', q), { keepFocus: true });
	}
	const olderEntries = $derived.by(() => {
		if (data.view !== 'entries' || !data.more || !data.entries?.length) return null;
		const q: Record<string, string> = { before: data.entries[data.entries.length - 1].created_at };
		if (data.currency) q.currency = data.currency;
		if (data.kind) q.kind = data.kind;
		return href('entries', q);
	});
	const olderActivity = $derived(
		data.view === 'activity' && data.more && data.activity?.length ? href('activity', { before: String(data.activity[data.activity.length - 1].id) }) : null
	);
	const detail = (d: Record<string, unknown> | null) => {
		if (!d) return '';
		const from = d.from as Record<string, string> | string | undefined;
		const to = d.to as Record<string, string> | string | undefined;
		if (from && to && typeof from === 'object' && typeof to === 'object')
			return `${Object.entries(from).map(([k, v]) => `${k} ${v}`).join(', ')} → ${Object.entries(to).map(([k, v]) => `${k} ${v}`).join(', ')}`;
		if (from && to) return `${from} → ${to}`;
		return Object.entries(d)
			.map(([k, v]) => `${k}: ${typeof v === 'object' ? JSON.stringify(v) : v}`)
			.join(' · ');
	};
</script>

<svelte:head><title>Ledger · Exchange admin · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Ledger</h1>
		<p class="lede">JEX's books: every entry, every account balance, and what admins changed. Entries can't be edited or deleted; a change is always a new entry.</p>

		<nav class="views" aria-label="Ledger views">
			<a href={href('entries')} aria-current={data.view === 'entries' ? 'page' : undefined}>Entries</a>
			<a href={href('accounts')} aria-current={data.view === 'accounts' ? 'page' : undefined}>Accounts</a>
			<a href={href('activity')} aria-current={data.view === 'activity' ? 'page' : undefined}>Admin activity</a>
		</nav>

		{#if data.view === 'entries'}
			<div class="filters form">
				<label>
					Currency
					<select bind:value={currency} onchange={filter}>
						<option value="">All</option>
						<option value="CWU">CWU</option>
						{#each data.currencies as c}<option value={c}>{c}</option>{/each}
					</select>
				</label>
				<label>
					Kind
					<select bind:value={kind} onchange={filter}>
						<option value="">All</option>
						{#each Object.entries(KINDS) as [k, label]}<option value={k}>{label}</option>{/each}
					</select>
				</label>
			</div>

			{#if data.entries?.length}
				<ul class="entries">
					{#each data.entries as e (e.id)}
						<li>
							<div class="eh">
								<span class="pill" class:warn={e.kind === 'adjustment' || e.kind === 'reversal'}>{KINDS[e.kind] ?? e.kind}</span>
								<span class="memo">{e.memo ?? ''}</span>
								<span class="note">{when(e.created_at)}</span>
							</div>
							<table>
								<tbody>
									{#each e.postings as p}
										<tr>
											<td>{p.account} <span class="note">· {ACCOUNT_KINDS[p.account_kind] ?? p.account_kind}</span></td>
											<td class="n num" class:up={!p.amount.startsWith('-')} class:down={p.amount.startsWith('-')}>{amt(p.amount, p.decimals)} {p.currency}</td>
										</tr>
									{/each}
								</tbody>
							</table>
							<p class="note id">Entry {e.id}{#if e.reverses}{' '}· reverses {e.reverses}{/if}</p>
						</li>
					{/each}
				</ul>
				{#if olderEntries}<p><a class="btn ghost" href={olderEntries}>Older entries</a></p>{/if}
			{:else}
				<p class="note">No entries match.</p>
			{/if}
		{:else if data.view === 'accounts'}
			<div class="scroll tbl">
				<table>
					<thead><tr><th>Account</th><th>Kind</th><th>Country</th><th class="n">Balance</th><th class="n">Entries</th></tr></thead>
					<tbody>
						{#each data.accounts ?? [] as a}
							<tr>
								<td>{a.label}{#if a.locked}{' '}<span class="pill plain">Locked</span>{/if}</td>
								<td>{ACCOUNT_KINDS[a.kind] ?? a.kind}</td>
								<td>{a.nation ?? '–'}{#if a.is_sandbox}{' '}<span class="pill warn">Test</span>{/if}</td>
								<td class="n num">{bal(a.balance, a.decimals)} {a.currency}</td>
								<td class="n num">{a.entries}</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
			<p class="note">"At member bank" accounts are contra accounts: minus the money JEX holds at that country's bank.</p>
		{:else}
			{#if data.activity?.length}
				<div class="scroll tbl">
					<table>
						<thead><tr><th>When</th><th>Who</th><th>What</th><th>Details</th></tr></thead>
						<tbody>
							{#each data.activity as x (x.id)}
								<tr>
									<td class="note nowrap">{when(x.at)}</td>
									<td>{x.who ?? 'System'}</td>
									<td><b>{ACTIONS[x.action] ?? x.action}</b>{#if x.nation || x.currency}<br /><span class="note">{[x.nation, x.currency].filter(Boolean).join(' · ')}</span>{/if}</td>
									<td class="note">
										{#if x.reason}<span class="reason">“{x.reason}”</span><br />{/if}
										{detail(x.details)}
										{#if x.journal}<br /><a href={href('entries')}>Ledger entry {x.journal.slice(0, 8)}…</a>{/if}
									</td>
								</tr>
							{/each}
						</tbody>
					</table>
				</div>
				{#if olderActivity}<p><a class="btn ghost" href={olderActivity}>Older</a></p>{/if}
			{:else}
				<p class="note">Nothing yet. Admin changes are recorded from now on.</p>
			{/if}
		{/if}
	</div>
</section>

<style>
	.views {
		display: flex;
		gap: 4px;
		margin: 8px 0 18px;
		border-bottom: 1px solid var(--line);
	}
	.views a {
		padding: 8px 12px;
		color: var(--ink2);
		text-decoration: none;
		font-weight: 600;
		font-size: 14px;
		border-bottom: 2px solid transparent;
		margin-bottom: -1px;
	}
	.views a[aria-current='page'] {
		color: var(--ink);
		border-bottom-color: var(--acc);
	}
	.filters {
		display: flex;
		gap: 12px;
		flex-wrap: wrap;
		margin-bottom: 16px;
	}
	.filters label {
		display: grid;
		gap: 4px;
		font-weight: 600;
		font-size: 14px;
		min-width: 180px;
	}
	.entries {
		list-style: none;
		padding: 0;
		margin: 0;
		display: grid;
		gap: 10px;
	}
	.entries li {
		margin: 0;
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
		padding: 12px 14px;
	}
	.eh {
		display: flex;
		gap: 10px;
		align-items: baseline;
		flex-wrap: wrap;
		margin-bottom: 6px;
	}
	.memo {
		flex: 1;
		font-weight: 600;
	}
	.entries table {
		width: 100%;
		font-size: 14px;
	}
	.entries td {
		padding: 4px 0;
		border: 0;
	}
	.n {
		text-align: right;
	}
	.id {
		margin: 6px 0 0;
		font-size: 12px;
	}
	.nowrap {
		white-space: nowrap;
	}
	.reason {
		color: var(--ink);
	}
</style>
