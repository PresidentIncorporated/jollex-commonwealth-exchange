<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { money, when, plain } from '$lib/bank/money';
	import FormModal from '$lib/components/FormModal.svelte';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const cur = $derived(data.site.currency!.code);
	const q = $derived(data.queues);
	const m = $derived(q.monitor);
	const can = $derived(data.overview.role !== 'viewer');
	const governor = $derived(data.overview.role === 'governor');
	const c = $derived(`${data.base}/console`);
	let decide = $state<{ al: (typeof q.alerts)[number]; to: 'dismiss' | 'freeze' } | null>(null);
	let editing = $state(false);
	const RULE: Record<string, string> = { large_payment: 'Large payment', daily_count: 'Many payments', daily_volume: 'Large daily total' };
</script>

<svelte:head><title>Monitoring · Console</title></svelte:head>

<h1>Monitoring</h1>
<p class="muted">Rules watch payments customers send. A payment that breaks a rule still goes through; it raises an alert here so someone can look at it.</p>

<h2>Open alerts <span class="chip" class:warn={q.alerts.length > 0}>{q.alerts.length}</span></h2>
{#if q.alerts.length === 0}
	<p class="muted">No alerts.{m ? '' : ' Set up the rules to start watching payments.'}</p>
{:else}
	<div class="scroll">
		<table>
			<thead><tr><th>When</th><th>Customer</th><th>Rule</th><th>What happened</th>{#if can}<th>Decide</th>{/if}</tr></thead>
			<tbody>
				{#each q.alerts as al (al.id)}
					<tr>
						<td>{when(al.created_at, t.theme.locale)}</td>
						<td>
							{#if al.customer_id}<a href="{c}/customers/{al.customer_id}">{al.customer}</a>{:else}–{/if}
							<br /><span class="mono muted">{al.account}</span>
							{#if al.account_status !== 'open'}{' '}<span class="chip warn">{al.account_status}</span>{/if}
						</td>
						<td>{RULE[al.rule]}</td>
						<td>{al.detail}{#if al.ref}<br /><a class="mono" href="{c}/transactions?q={al.ref}">{al.ref}</a>{/if}</td>
						{#if can}
							<td>
								<div class="row">
									<button type="button" class="btn small ghost" onclick={() => (decide = { al, to: 'dismiss' })}>Dismiss</button>
									{#if al.account_status === 'open'}<button type="button" class="btn small danger" onclick={() => (decide = { al, to: 'freeze' })}>Freeze account</button>{/if}
								</div>
							</td>
						{/if}
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
{/if}

<div class="spread" style="margin-top:28px">
	<h2>Rules</h2>
	{#if governor}<button type="button" class="btn small" onclick={() => (editing = true)}>Edit rules</button>{/if}
</div>
<div class="scroll">
	<table>
		<thead><tr><th>Rule</th><th>Raises an alert</th></tr></thead>
		<tbody>
			<tr><td>{RULE.large_payment}</td><td>{m?.large_payment != null ? `A single payment of at least ${money(t.theme, String(m.large_payment), dec)}` : 'Off'}</td></tr>
			<tr><td>{RULE.daily_count}</td><td>{m?.daily_count != null ? `More than ${m.daily_count} payments from one account in 24 hours` : 'Off'}</td></tr>
			<tr><td>{RULE.daily_volume}</td><td>{m?.daily_volume != null ? `More than ${money(t.theme, String(m.daily_volume), dec)} from one account in 24 hours` : 'Off'}</td></tr>
		</tbody>
	</table>
</div>
<p class="muted" style="margin-top:10px">{m ? `Last changed ${when(m.updated_at, t.theme.locale)}. ` : ''}{governor ? '' : 'Only governors can change the rules.'}</p>

<FormModal bind:open={editing} title="Monitoring rules" action="?/monitorSet" submit="Save rules">
	<p class="muted">Leave a box empty to turn that rule off.</p>
	<label>Any single payment of at least ({cur}) <input name="large" inputmode="decimal" value={plain(m?.large_payment, dec)} placeholder="Off" /></label>
	<label>More than this many payments from one account in 24 hours <input name="count" inputmode="numeric" value={m?.daily_count ?? ''} placeholder="Off" /></label>
	<label>More than this from one account in 24 hours ({cur}) <input name="volume" inputmode="decimal" value={plain(m?.daily_volume, dec)} placeholder="Off" /></label>
</FormModal>

{#if decide}
	<FormModal open onclose={() => (decide = null)} title={decide.to === 'freeze' ? 'Freeze this account?' : 'Dismiss this alert?'} action="?/alertDecide" submit={decide.to === 'freeze' ? 'Freeze account' : 'Dismiss'} danger={decide.to === 'freeze'}>
		<p><b>{decide.al.customer ?? 'Account'}</b> <span class="mono">{decide.al.account}</span><br />{decide.al.detail}</p>
		<input type="hidden" name="id" value={decide.al.id} />
		<input type="hidden" name="action" value={decide.to} />
		<label>Why <input name="note" required minlength="5" maxlength="500" /><span class="hint">Kept in the audit log.</span></label>
	</FormModal>
{/if}
