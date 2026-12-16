<script lang="ts">
	import { cwu } from '$lib/format';
	let { data } = $props();
	const ex = $derived(data.exchange);
	const open = $derived(ex.markets.filter((m) => m.status === 'active').length);
	const verified = $derived(data.links.filter((l) => l.link_status === 'verified' || l.link_status === 'hosted').length);
	const day = 864e5;
	// A price fall this big in 24 hours may mean a country printed money and sold it into its jar.
	// It only flags the jar for a look; pausing is still a person's decision (Admin → Jars).
	const DROP_FLAG = -25;
	const fmtPct = (n: number) => `${Math.abs(n).toLocaleString('en-US', { maximumFractionDigits: 1 })}%`;
	// Things that need someone from the JEX team, most urgent first.
	const todo = $derived([
		...data.tickers
			.filter((t) => t.change_24h <= DROP_FLAG && ex.markets.some((m) => m.code === t.code && m.status === 'active'))
			.map((t) => ({ href: `/exchange/${t.code}`, text: `${t.code} fell ${fmtPct(t.change_24h)} in 24 hours: check for printing or dumping, and pause the jar if needed`, kind: 'bad' })),
		...(data.pendingApplications ? [{ href: '/admin/applications', text: `${data.pendingApplications} membership application${data.pendingApplications === 1 ? '' : 's'} to review`, kind: 'warn' }] : []),
		...ex.approved_applications.map((a) => ({ href: '/admin/countries', text: `Add ${a.country_name}: its application was approved`, kind: 'warn' })),
		...data.links.filter((l) => l.link_status === 'failed').map((l) => ({ href: '/admin/connections', text: `${l.name}: the bank connection test failed`, kind: 'bad' })),
		...data.links.filter((l) => l.link_status === 'verified' && l.last_check_at && Date.now() - Date.parse(l.last_check_at) > day && !l.listed).map((l) => ({ href: '/admin/connections', text: `${l.name}: the last connection test is over 24 hours old`, kind: 'warn' })),
		...data.links.filter((l) => !l.listed && !l.blocker && l.currency).map((l) => ({ href: '/admin/jars', text: `${l.currency} is ready to list: open its jar`, kind: 'good' })),
		...ex.markets.filter((m) => m.status === 'paused').map((m) => ({ href: '/admin/jars', text: `The ${m.code} jar is paused${m.paused_reason ? `: ${m.paused_reason}` : ''}`, kind: 'warn' }))
	]);
</script>

<svelte:head><title>Overview · Exchange admin · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Overview</h1>
		<div class="kpis">
			<a class="kpi" href="/exchange"><span>Left in the Reserve</span><b class="num">{cwu(ex.reserve_micro, 0)} <small>CWU</small></b></a>
			<a class="kpi" href="/admin/countries"><span>Countries</span><b class="num">{ex.nations.length}</b></a>
			<a class="kpi" href="/admin/jars"><span>Jars open</span><b class="num">{open} <small>/ {ex.markets.length}</small></b></a>
			<a class="kpi" href="/admin/connections"><span>Banks connected</span><b class="num">{verified} <small>/ {data.links.length}</small></b></a>
			<a class="kpi" href="/admin/applications"><span>Applications waiting</span><b class="num">{data.pendingApplications}</b></a>
		</div>

		<h2>Needs attention</h2>
		{#if todo.length === 0}
			<div class="empty"><b>All clear</b>Nothing is waiting on the JEX team.</div>
		{:else}
			<ul class="todo">
				{#each todo as t}<li class={t.kind}><a href={t.href}>{t.text}<span>→</span></a></li>{/each}
			</ul>
		{/if}

		<h2>Road to listing</h2>
		<div class="scroll panel">
			<table>
				<thead><tr><th>Country</th><th>Bank</th><th>Next step</th></tr></thead>
				<tbody>
					{#each data.links as l}
						<tr>
							<td><b>{l.code}</b> {l.name}{#if l.is_sandbox}{' '}<span class="pill warn">Test</span>{/if}</td>
							<td>
								{#if l.link_status === 'verified' || l.link_status === 'hosted'}<span class="pill good">{l.link_status === 'hosted' ? 'Hosted' : 'Connected'}</span>
								{:else if l.link_status === 'failed'}<span class="pill warn">Test failed</span>
								{:else if l.link_status === 'unverified'}<span class="pill plain">Not tested</span>
								{:else}<span class="pill plain">{l.link_status === 'not_set_up' ? 'Bank not set up' : 'Not connected'}</span>{/if}
							</td>
							<td class="note">{l.listed ? 'Listed' : l.blocker ? l.blocker.charAt(0).toUpperCase() + l.blocker.slice(1) : 'Ready to list'}</td>
						</tr>
					{/each}
				</tbody>
			</table>
		</div>
	</div>
</section>

<style>
	.kpis {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(150px, 1fr));
		gap: 12px;
		margin: 16px 0 8px;
	}
	@media (max-width: 600px) {
		/* The big Reserve number gets its own row; the four counts sit two by two. */
		.kpis {
			grid-template-columns: 1fr 1fr;
		}
		.kpi:first-child {
			grid-column: 1 / -1;
		}
	}
	.kpi {
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
		padding: 14px 16px;
		display: grid;
		gap: 2px;
		color: var(--ink);
		text-decoration: none;
	}
	.kpi:hover {
		border-color: var(--ink2);
	}
	.kpi span {
		font-size: 12px;
		color: var(--ink2);
		text-transform: uppercase;
		letter-spacing: 0.04em;
	}
	.kpi b {
		font: 600 22px 'Space Grotesk', sans-serif;
	}
	.kpi small {
		font-size: 13px;
		color: var(--ink2);
	}
	h2 {
		margin-top: 28px;
	}
	.todo {
		list-style: none;
		padding: 0;
		margin: 0;
		display: grid;
		gap: 6px;
	}
	.todo li {
		margin: 0;
	}
	.todo a {
		display: flex;
		justify-content: space-between;
		gap: 12px;
		padding: 12px 14px;
		background: var(--panel);
		border: 1px solid var(--line);
		border-left: 3px solid var(--ink2);
		border-radius: 8px;
		color: var(--ink);
		text-decoration: none;
	}
	.todo a:hover {
		background: var(--panel2);
	}
	.todo .warn a {
		border-left-color: #f0b90b;
	}
	.todo .bad a {
		border-left-color: var(--down);
	}
	.todo .good a {
		border-left-color: var(--up);
	}
	.panel {
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
	}
	.panel tr:last-child td {
		border-bottom: 0;
	}
</style>
