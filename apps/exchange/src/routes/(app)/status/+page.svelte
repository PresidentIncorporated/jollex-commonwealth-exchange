<script lang="ts">
	import FormModal from '$lib/components/FormModal.svelte';
	import { invalidateAll } from '$app/navigation';
	import { cwu, formatUnits, tierLabel } from '$lib/format';
	import type { Tier } from '@jex/core';
	import type { Check } from './+page.server';

	let { data } = $props();
	let addMaintainer = $state(false);
	let dropMaintainer = $state('');
	const ops = $derived(data.ops);

	const ago = (iso: string | null) => {
		if (!iso) return 'Never';
		const s = (Date.now() - Date.parse(iso)) / 1000;
		if (s < 90) return 'just now';
		if (s < 5400) return `${Math.round(s / 60)} min ago`;
		if (s < 129600) return `${Math.round(s / 3600)} h ago`;
		return `${Math.round(s / 86400)} days ago`;
	};
	const plural = (n: number, word: string) => `${n} ${word}${n === 1 ? '' : 's'}`;
	const hoursSince = (iso: string | null) => (iso ? (Date.now() - Date.parse(iso)) / 3.6e6 : Infinity);
	const mb = (b: number) => `${(b / 1024 / 1024).toFixed(1)} MB`;
	const money = (minor: string | null, d: number | null, code: string | null) =>
		minor == null || d == null ? '–' : `${formatUnits(minor, d, d)} ${code ?? ''}`;

	// Integrity: every one of these must hold, or money may be wrong.
	const integrity = $derived.by((): Check[] => {
		if (!ops) return [];
		const i = ops.integrity;
		const off = (i.guards ?? []).filter((g) => !g.enabled);
		return [
			{ name: 'CWU total', state: i.cwu_total_micro === i.cwu_expected_micro ? 'ok' : 'fail', detail: `${cwu(i.cwu_total_micro, 0)} of ${cwu(i.cwu_expected_micro, 0)} CWU` },
			{ name: 'Journals balance', state: i.unbalanced_journals ? 'fail' : 'ok', detail: i.unbalanced_journals ? `${i.unbalanced_journals} unbalanced` : 'Every journal sums to zero per currency' },
			{ name: 'No overdrafts', state: i.overdrawn_accounts ? 'fail' : 'ok', detail: i.overdrawn_accounts ? `${i.overdrawn_accounts} accounts below zero` : 'No account below zero' },
			{ name: 'Locked CWU kept', state: i.jars_below_start ? 'fail' : 'ok', detail: i.jars_below_start ? `${i.jars_below_start} jars below 75% of their starting CWU` : 'Every jar holds at least 75% of its starting CWU' },
			{ name: 'Hosted bank ledgers', state: i.bank_ledgers_off ? 'fail' : 'ok', detail: i.bank_ledgers_off ? `${i.bank_ledgers_off} banks don't add up` : 'Every bank adds up to zero' },
			{ name: 'Guards on', state: off.length ? 'fail' : 'ok', detail: off.length ? `Off: ${off.map((g) => g.trigger).join(', ')}` : `${(i.guards ?? []).length} triggers enabled` }
		];
	});

	type Flag = { state: 'warn' | 'fail'; text: string };
	const connectedFlags = (n: NonNullable<typeof ops>['connected'][number]): Flag[] => {
		const f: Flag[] = [];
		if (!n.currency) f.push({ state: 'warn', text: 'No currency yet' });
		if (!n.active_keys) f.push({ state: 'warn', text: 'No API key' });
		else if (hoursSince(n.last_key_use) > 48) f.push({ state: 'warn', text: 'API key not used in 2 days' });
		if (n.last_statement && !n.last_statement.matches) f.push({ state: 'fail', text: 'Balance differs' });
		if (n.jar && (!n.last_statement || hoursSince(n.last_statement.received_at) > 26)) f.push({ state: 'warn', text: 'No statement in 24 h' });
		if (n.tier === 'suspended') f.push({ state: 'fail', text: 'Suspended' });
		return f;
	};
	const hostedFlags = (n: NonNullable<typeof ops>['hosted'][number]): Flag[] => {
		const f: Flag[] = [];
		if (!n.currency) f.push({ state: 'warn', text: 'No currency yet' });
		else if (!n.has_bank) f.push({ state: 'warn', text: 'Bank not set up' });
		else if (!n.governors) f.push({ state: 'fail', text: 'No governor' });
		if (n.frozen_accounts) f.push({ state: 'warn', text: `${n.frozen_accounts} frozen accounts` });
		if (n.tier === 'suspended') f.push({ state: 'fail', text: 'Suspended' });
		return f;
	};

	const problems = $derived.by(() => {
		if (!ops) return data.checks.filter((c) => c.state !== 'ok').length || 1;
		return (
			data.checks.filter((c) => c.state !== 'ok').length +
			integrity.filter((c) => c.state !== 'ok').length +
			ops.connected.filter((n) => !n.is_sandbox && connectedFlags(n).length).length +
			ops.hosted.filter((n) => !n.is_sandbox && hostedFlags(n).length).length
		);
	});
	const failing = $derived(
		data.checks.some((c) => c.state === 'fail') || integrity.some((c) => c.state === 'fail')
	);

	let refreshing = $state(false);
	async function refresh() {
		refreshing = true;
		await invalidateAll();
		refreshing = false;
	}
	const LABEL = { ok: 'OK', warn: 'Check', fail: 'Problem' } as const;
</script>

<svelte:head><title>Status · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<div class="head">
			<h1>Status</h1>
			<button class="btn ghost" onclick={refresh} disabled={refreshing}>{refreshing ? 'Checking…' : 'Check again'}</button>
		</div>
		<p class="lede">Health of the exchange, the API, connected members' links and hosted banks.</p>

		<div class="banner" class:bad={failing} class:meh={!failing && problems > 0}>
			{#if failing}
				<b>Something is wrong.</b> See the items marked Problem below.
			{:else if problems}
				<b>{problems} {problems === 1 ? 'thing needs' : 'things need'} a look.</b> Nothing is broken.
			{:else}
				<b>Everything is working.</b>
			{/if}
			<span class="note">Checked {ops ? new Date(ops.checked_at).toLocaleTimeString('en-GB', { timeZone: 'UTC' }) + ' UTC' : 'just now'}</span>
		</div>

		<h2>Services</h2>
		<div class="checks">
			{#each data.checks as c}
				<div class="check {c.state}">
					<span class="dot"></span>
					<div><b>{c.name}</b><span class="note">{c.detail}</span></div>
					<span class="ms">{LABEL[c.state]}{#if c.ms != null}<br /><span class="note">{c.ms} ms</span>{/if}</span>
				</div>
			{/each}
		</div>

		{#if ops}
			<h2>Ledger checks</h2>
			<div class="checks">
				{#each integrity as c}
					<div class="check {c.state}">
						<span class="dot"></span>
						<div><b>{c.name}</b><span class="note">{c.detail}</span></div>
						<span class="ms">{LABEL[c.state]}</span>
					</div>
				{/each}
			</div>
		{/if}
	</div>
</section>

{#if ops}
	<section class="band alt">
		<div class="wrap">
			<h2>Connected members</h2>
			<p class="note">
				Countries running their own central bank, linked by the <a href="/developers">API</a>.
				{plural(ops.api.active_keys, 'active key')}, {ops.api.keys_used_24h} used in the last 24 h, {plural(ops.api.statements_24h, 'statement')} in the last 24 h.
			</p>
			{#if ops.connected.length === 0}
				<div class="empty"><b>No connected members yet</b>Add one on <a href="/admin/countries">Admin → Countries</a>; its representative connects the bank.</div>
			{:else}
				<div class="scroll">
					<table>
						<thead><tr><th>Country</th><th>Jar</th><th>API key</th><th>Last statement</th><th class="n">JEX's account there</th><th>Needs a look</th></tr></thead>
						<tbody>
							{#each ops.connected as n}
								{@const flags = connectedFlags(n)}
								<tr>
									<td><b>{n.code}</b> {n.name}{#if n.is_sandbox}{' '}<span class="pill warn">Test</span>{/if}<br /><span class="note">{tierLabel(n.tier as Tier)}</span></td>
									<td>{n.jar === 'active' ? 'Open' : n.jar === 'paused' ? 'Paused' : 'None'}</td>
									<td>{n.active_keys ? `${n.active_keys} active` : 'None'}<br /><span class="note">{n.last_key_use ? `Used ${ago(n.last_key_use)}` : 'Never used'}</span></td>
									<td>
										{#if n.last_statement}
											{#if n.last_statement.matches}<span class="pill good">Matches</span>{:else}<span class="pill warn">Differs</span>{/if}
											<br /><span class="note">{ago(n.last_statement.received_at)}</span>
										{:else}<span class="note">None</span>{/if}
									</td>
									<td class="n">
										{money(n.expected_balance, n.decimals, n.currency)}
										{#if n.last_statement && !n.last_statement.matches}<br /><span class="note">bank says {money(n.last_statement.reported, n.decimals, n.currency)}</span>{/if}
									</td>
									<td>{#each flags as fl}<span class="pill" class:warn={fl.state === 'warn'} class:bad={fl.state === 'fail'}>{fl.text}</span> {:else}<span class="pill good">OK</span>{/each}</td>
								</tr>
							{/each}
						</tbody>
					</table>
				</div>
			{/if}

			<h2>Hosted banks</h2>
			<p class="note">Countries whose central bank runs on JEX at /bank/&lt;code&gt;.</p>
			{#if ops.hosted.length === 0}
				<div class="empty"><b>No hosted banks yet</b></div>
			{:else}
				<div class="scroll">
					<table>
						<thead><tr><th>Bank</th><th>Staff</th><th>Customers</th><th class="n">Money supply</th><th>Activity</th><th>Theme</th><th>Needs a look</th></tr></thead>
						<tbody>
							{#each ops.hosted as n}
								{@const flags = hostedFlags(n)}
								<tr>
									<td>
										{#if n.has_bank}<a href="/bank/{n.code.toLowerCase()}"><b>{n.code}</b> {n.name}</a>{:else}<b>{n.code}</b> {n.name}{/if}
										{#if n.is_sandbox}{' '}<span class="pill warn">Test</span>{/if}
										<br /><span class="note">{tierLabel(n.tier as Tier)} · jar {n.jar === 'active' ? 'open' : n.jar === 'paused' ? 'paused' : 'none'}</span>
									</td>
									<td>{n.staff}<br /><span class="note">{n.governors} governor{n.governors === 1 ? '' : 's'}</span></td>
									<td>{n.customers_active} active<br /><span class="note">{n.customers_pending} waiting</span></td>
									<td class="n">{money(n.money_supply, n.decimals, n.currency)}<br /><span class="note">{n.accounts} accounts</span></td>
									<td>{n.transfers_24h} transfers today<br /><span class="note">{n.last_transfer_at ? `Last ${ago(n.last_transfer_at)}` : 'No transfers yet'}</span></td>
									<td>{n.theme_version ? `v${n.theme_version}` : 'Default'}{#if n.theme_updated_at}<br /><span class="note">{ago(n.theme_updated_at)}</span>{/if}</td>
									<td>{#each flags as fl}<span class="pill" class:warn={fl.state === 'warn'} class:bad={fl.state === 'fail'}>{fl.text}</span> {:else}<span class="pill good">OK</span>{/each}</td>
								</tr>
							{/each}
						</tbody>
					</table>
				</div>
			{/if}
		</div>
	</section>

	<section class="band">
		<div class="wrap g2">
			<div>
				<h2>Infrastructure</h2>
				<dl class="facts">
					<dt>Site</dt><dd>{data.deploy.where}{#if data.deploy.region}{' '}· {data.deploy.region}{/if}</dd>
					<dt>Environment</dt><dd>{data.deploy.environment}</dd>
					{#if data.deploy.commit}<dt>Version</dt><dd><code>{data.deploy.commit}</code></dd>{/if}
					<dt>Node</dt><dd>{data.deploy.node}</dd>
					<dt>Database</dt><dd>{data.deploy.database}</dd>
					<dt>Postgres</dt><dd>{ops.database.postgres}, {mb(ops.database.size_bytes)}</dd>
					<dt>Latest migration</dt><dd><code>{ops.database.latest_migration ?? 'unknown'}</code></dd>
					<dt>Open applications</dt><dd><a href="/admin/applications">{ops.open_applications}</a></dd>
				</dl>
				<h3 class="sub">Dashboards</h3>
				<ul>
					<li><a href="https://vercel.com/jollaria/jollex-commonwealth-exchange" target="_blank" rel="noopener">Vercel project</a> (deployments, logs)</li>
					{#if data.deploy.dbRef}<li><a href="https://supabase.com/dashboard/project/{data.deploy.dbRef}" target="_blank" rel="noopener">Supabase project</a> (database, auth, logs)</li>{/if}
					<li><a href="https://github.com/Jollarian-Federation/jollex-commonwealth-exchange" target="_blank" rel="noopener">Source code</a></li>
					<li><a href="/developers">API documentation</a> · <a href="/api/v1">API index</a></li>
				</ul>
			</div>
			<div>
				<h2>Recent incidents</h2>
				{#if ops.recent_incidents.length === 0}
					<p class="note">None on record.</p>
				{:else}
					<ul class="plain">
						{#each ops.recent_incidents as i}
							<li><span class="pill" class:warn={i.severity !== 'info'}>{i.severity}</span> <b>{i.nation}</b>: {i.summary} <span class="note">{ago(i.created_at)}</span></li>
						{/each}
					</ul>
				{/if}

				<h2 id="team">Team</h2>
				<p class="note">Admins run the exchange, each at their own <a href="/admin/team">level</a>. Maintainers can only see this page.</p>
				<dl class="facts">
					<dt>Admins</dt><dd>{ops.team.admins.join(', ') || '–'}</dd>
					<dt>Maintainers</dt>
					<dd>
						{#each ops.team.maintainers as m}
							<div class="mt">{m.email}{#if data.isDirector}{' '}<button type="button" class="btn ghost" onclick={() => (dropMaintainer = m.email)}>Remove</button>{/if}</div>
						{:else}None yet{/each}
					</dd>
				</dl>
				{#if data.isDirector}
					<button type="button" class="btn ghost" onclick={() => (addMaintainer = true)}>Add maintainer</button>
				{/if}
			</div>
		</div>
	</section>
{/if}

<FormModal bind:open={addMaintainer} title="Add a maintainer" action="?/maintainer" submit="Add maintainer" busyLabel="Adding…">
	<label>Email of their JEX login <input name="email" type="email" required /><span class="hint">They can see this page and nothing else.</span></label>
	<input type="hidden" name="on" value="1" />
</FormModal>
<FormModal open={!!dropMaintainer} onclose={() => (dropMaintainer = '')} title="Remove this maintainer?" action="?/maintainer" submit="Remove" danger>
	<p>{dropMaintainer} will no longer see the status page.</p>
	<input type="hidden" name="email" value={dropMaintainer} />
	<input type="hidden" name="on" value="0" />
</FormModal>

<style>
	.mt {
		display: flex;
		flex-wrap: wrap;
		align-items: center;
		gap: 4px 10px;
	}
	.mt .btn {
		min-height: 26px !important;
		padding: 0 10px;
		font-size: 12px !important;
	}
	.sub {
		margin-top: 24px;
	}
	.head {
		display: flex;
		align-items: center;
		justify-content: space-between;
		gap: 12px;
		flex-wrap: wrap;
	}
	h2 {
		margin-top: 28px;
	}
	.banner {
		display: flex;
		justify-content: space-between;
		gap: 12px;
		flex-wrap: wrap;
		padding: 14px 18px;
		border-radius: 12px;
		border: 1px solid #9bd3b0;
		background: #eaf7ef;
		margin-top: 16px;
	}
	.banner.meh {
		border-color: #e6c86e;
		background: #fdf6e0;
	}
	.banner.bad {
		border-color: #e39a9a;
		background: #fdecec;
	}
	.checks {
		display: grid;
		grid-template-columns: repeat(auto-fill, minmax(min(100%, 300px), 1fr));
		gap: 10px;
	}
	.check {
		display: grid;
		grid-template-columns: auto 1fr auto;
		gap: 12px;
		align-items: center;
		padding: 12px 14px;
		border: 1px solid var(--line);
		border-radius: 12px;
		background: var(--panel);
	}
	.check div {
		display: grid;
		gap: 2px;
		min-width: 0;
	}
	.check .ms {
		text-align: right;
		font-weight: 600;
		font-size: 14px;
	}
	.dot {
		width: 12px;
		height: 12px;
		border-radius: 50%;
		background: #2e9e5b;
	}
	.warn .dot {
		background: #d9a400;
	}
	.fail .dot {
		background: #c93c3c;
	}
	.pill.bad {
		background: #fdecec;
		color: #9b1c1c;
		border-color: #e39a9a;
	}
	.plain {
		list-style: none;
		padding: 0;
		display: grid;
		gap: 8px;
	}
</style>
