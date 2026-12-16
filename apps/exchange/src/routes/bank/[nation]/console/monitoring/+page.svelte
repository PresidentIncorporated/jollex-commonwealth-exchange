<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { when, plain } from '$lib/bank/money';
	import Flash from '$lib/bank/Flash.svelte';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const dec = $derived(data.site.currency!.decimals);
	const cur = $derived(data.site.currency!.code);
	const q = $derived(data.queues);
	const m = $derived(q.monitor);
	const can = $derived(data.overview.role !== 'viewer');
	const governor = $derived(data.overview.role === 'governor');
	const c = $derived(`${data.base}/console`);
	const RULE: Record<string, string> = { large_payment: 'Large payment', daily_count: 'Many payments', daily_volume: 'Large daily total' };
</script>

<svelte:head><title>Monitoring · Console</title></svelte:head>

<h1>Monitoring</h1>
<p class="muted">Rules watch payments customers send. A payment that breaks a rule still goes through; it raises an alert here so someone can look at it.</p>
<Flash {form} />

<h2>Open alerts <span class="chip" class:warn={q.alerts.length > 0}>{q.alerts.length}</span></h2>
{#if q.alerts.length === 0}
	<p class="muted">No alerts.{m ? '' : ' Set up the rules below to start watching payments.'}</p>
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
								<form method="POST" action="?/alertDecide" class="row">
									<input type="hidden" name="id" value={al.id} />
									<input name="note" required minlength="5" maxlength="500" placeholder="Why (kept in the audit log)" style="flex:1;min-width:160px" aria-label="Note for this alert" />
									<button class="btn small ghost" name="action" value="dismiss">Dismiss</button>
									{#if al.account_status === 'open'}<button class="btn small danger" name="action" value="freeze">Freeze account</button>{/if}
								</form>
							</td>
						{/if}
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
{/if}

<h2>Rules</h2>
<form method="POST" action="?/monitorSet" class="panel plain" style="max-width:560px">
	<p class="muted" style="margin-top:0">Leave a box empty to turn that rule off.{governor ? '' : ' Only governors can change the rules.'}</p>
	<label for="large">Alert on any single payment of at least ({cur})</label>
	<input id="large" name="large" inputmode="decimal" value={plain(m?.large_payment, dec)} disabled={!governor} placeholder="Off" />
	<label for="count">Alert when one account sends more than this many payments in 24 hours</label>
	<input id="count" name="count" inputmode="numeric" value={m?.daily_count ?? ''} disabled={!governor} placeholder="Off" />
	<label for="volume">Alert when one account sends more than this in 24 hours ({cur})</label>
	<input id="volume" name="volume" inputmode="decimal" value={plain(m?.daily_volume, dec)} disabled={!governor} placeholder="Off" />
	{#if governor}<p style="margin-top:14px"><button class="btn">Save rules</button></p>{/if}
	{#if m}<p class="muted" style="font-size:13px">Last changed {when(m.updated_at, t.theme.locale)}.</p>{/if}
</form>
