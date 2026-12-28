<script lang="ts">
	import { page } from '$app/state';
	import { hasLevel, type AdminLevel } from '$lib/adminLevel';
	import FormModal from '$lib/components/FormModal.svelte';
	import { cwu, formatUnits } from '$lib/format';
	import { fmtRate, priceInCwuNumber } from '$lib/rates';

	let { data } = $props();
	const can = (need: AdminLevel) => hasLevel(page.data.user?.admin_level, need);
	const ex = $derived(data.exchange);
	const unlisted = $derived(data.links.filter((l) => l.currency && !l.listed));

	type Market = (typeof ex.markets)[number];
	let modal = $state<'' | 'open' | 'resize' | 'fee' | 'restore' | 'status'>('');
	const close = () => (modal = '');
	// The jar a pop-up is about.
	let m = $state<Market | null>(null);
	let amount = $state('');
	function show(what: typeof modal, x: Market) {
		m = x;
		amount = what === 'resize' ? formatUnits(x.set_currency, x.decimals, 0).replace(/,/g, '') : '';
		modal = what;
	}
	// The currency whose jar is being opened.
	let cur = $state<(typeof unlisted)[number] | null>(null);
	const dec = $derived(cur?.decimals ?? 2);
	// What JEX's account at the bank holds, in whole units, to suggest the most the jar can take.
	const held = $derived(cur?.balance ? formatUnits(cur.balance, dec, dec) : null);
	function startOpen(l: (typeof unlisted)[number]) {
		cur = l;
		amount = '';
		modal = 'open';
	}
</script>

<svelte:head><title>Jars · Exchange admin · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Jars</h1>
		<p class="lede">A currency is listed when its jar opens. A jar can only open once the country's bank is connected (jex-bank/2) and JEX's account there holds exactly the amount put in, on top of anything JEX's books already hold there. Its <b>set size</b> is what was put in; trades move it away. Every change is an entry in the <a href="/admin/ledger">ledger</a>.</p>

		<div class="scroll tbl">
			<table>
				<thead><tr><th>Jar</th><th class="n">Price (CWU)</th><th class="n">Currency</th><th class="n">CWU</th><th class="n">Set size</th><th class="n">Fee</th><th>Trades</th><th>Status</th><th></th></tr></thead>
				<tbody>
					{#each ex.markets as x}
						<tr>
							<td><a href="/exchange/{x.code}"><b>{x.code}</b></a> <span class="note">{x.nation_name}</span>{#if x.is_sandbox}{' '}<span class="pill warn">Test</span>{/if}</td>
							<td class="n num">{fmtRate(priceInCwuNumber(x))}</td>
							<td class="n num">{formatUnits(x.currency_reserve, x.decimals, 0)}</td>
							<td class="n num">{cwu(x.cwu_reserve, 0)}</td>
							<td class="n num">{formatUnits(x.set_currency, x.decimals, 0)} {x.code}<br /><span class="note">{cwu(x.starting_cwu, 0)} CWU</span></td>
							<td class="n num">{x.fee_bps / 100}%</td>
							<td>{#if x.at_set_size}<span class="pill plain">At set size</span>{:else}<span class="pill warn">Traded</span>{/if}</td>
							<td>{#if x.status === 'active'}<span class="pill good">Open</span>{:else}<span class="pill warn">Paused</span>{#if x.paused_reason}<br /><span class="note">{x.paused_reason}</span>{/if}{/if}</td>
							<td>
								<div class="acts end">
									{#if x.at_set_size}
										<button type="button" class="btn ghost sm" disabled={!can('director')} onclick={() => show('resize', x)}>Change size</button>
									{:else}
										<button type="button" class="btn ghost sm" disabled={!can('director')} onclick={() => show('restore', x)}>Restore size</button>
									{/if}
									<button type="button" class="btn ghost sm" disabled={!can('director')} onclick={() => show('fee', x)}>Change fee</button>
									<button type="button" class="btn ghost sm" disabled={!can(x.status === 'active' ? 'reviewer' : 'manager')} onclick={() => show('status', x)}>{x.status === 'active' ? 'Pause' : 'Reopen'}</button>
								</div>
							</td>
						</tr>
					{:else}
						<tr><td colspan="9" class="note">No jars yet.</td></tr>
					{/each}
				</tbody>
			</table>
		</div>

		<h2 class="sec">Not listed yet</h2>
		{#if unlisted.length === 0}
			<p class="note">Every country with a currency already has a jar.</p>
		{:else}
			<div class="scroll tbl">
				<table>
					<thead><tr><th>Currency</th><th>What's missing</th><th class="n">JEX holds</th><th></th></tr></thead>
					<tbody>
						{#each unlisted as l}
							<tr>
								<td><b>{l.currency}</b> <span class="note">{l.name}</span></td>
								<td>{#if l.blocker}<span class="note why">{l.blocker}</span>{:else}<span class="pill good">Ready</span>{/if}</td>
								<td class="n num">{l.balance ? `${formatUnits(l.balance, l.decimals ?? 2, l.decimals ?? 2)} ${l.currency}` : '–'}</td>
								<td><div class="acts end"><button type="button" class="btn sm" disabled={!!l.blocker || !can('director')} onclick={() => startOpen(l)}>Open jar</button></div></td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		{/if}
	</div>
</section>

{#if cur}
	<FormModal open={modal === 'open'} onclose={close} title="Open the {cur.currency} jar" action="?/openPool" submit="Open jar" busyLabel="Opening…" disabled={!can('director')}>
		<p class="note">Every jar opens 1:1: the currency comes from JEX's account at the country's bank and the same number of CWU from the Reserve. At most a quarter of that CWU can ever be paid out. JEX's account must hold exactly the jar's amount.</p>
		<input type="hidden" name="currency" value={cur.currency} />
		<label>Amount of {cur.currency} <input name="amount" inputmode="decimal" bind:value={amount} required /><span class="hint">{dec} decimal places · at most 1,000,000{held ? ` · JEX holds ${held}` : ''}</span></label>
		<label>Fee (%) <input name="fee" inputmode="decimal" value="0.3" required /><span class="hint">0 to 10 · you can change it later</span></label>
		{#if Number(amount.replace(/,/g, '')) > 0}<p class="note">The jar gets {amount} {cur.currency} and {amount} CWU. Opening price: 1 {cur.currency} = 1 CWU.</p>{/if}
	</FormModal>
{/if}

{#if m}
	<FormModal open={modal === 'resize'} onclose={close} title="Change the {m.code} jar's size" action="?/resize" submit="Change size" disabled={!can('director')}>
		<p class="note">Jars stay 1:1. To add, the currency must already be in JEX's account at the bank; the CWU comes from the Reserve. Currency taken out stays in JEX's account, set aside for JEX, and the CWU goes back to the Reserve.</p>
		<input type="hidden" name="currency" value={m.code} />
		<label>{m.code} in the jar <input name="amount" inputmode="decimal" bind:value={amount} required /><span class="hint">At most 1,000,000 · the same number of CWU goes in</span></label>
		<label>Reason <input name="reason" required minlength="5" maxlength="500" /></label>
	</FormModal>

	<FormModal open={modal === 'fee'} onclose={close} title="Change the {m.code} jar's fee" action="?/fee" submit="Change fee" disabled={!can('director')}>
		<p class="note">New quotes use the new fee at once. A swap already waiting for its payment is refunded if the new fee takes it below the minimum that person was promised.</p>
		<input type="hidden" name="currency" value={m.code} />
		<label>Fee (%) <input name="fee" inputmode="decimal" value={m.fee_bps / 100} required /><span class="hint">Now {m.fee_bps / 100}% · 0 to 10</span></label>
		<label>Reason <input name="reason" required minlength="5" maxlength="500" /></label>
	</FormModal>

	<FormModal open={modal === 'restore'} onclose={close} title="Restore the {m.code} jar" action="?/restore" submit="Restore" busyLabel="Restoring…" disabled={!can('director')}>
		<p class="note">Puts the jar back to exactly its set size with one adjustment entry: currency to or from JEX's account at the bank, CWU to or from the Reserve.</p>
		<p>Now: <b>{formatUnits(m.currency_reserve, m.decimals, 0)} {m.code} / {cwu(m.cwu_reserve, 0)} CWU</b><br />Set size: <b>{formatUnits(m.set_currency, m.decimals, 0)} {m.code} / {cwu(m.starting_cwu, 0)} CWU</b></p>
		<input type="hidden" name="currency" value={m.code} />
		<label>Reason <input name="reason" required minlength="5" maxlength="500" /></label>
	</FormModal>

	<FormModal open={modal === 'status'} onclose={close} title={m.status === 'active' ? `Pause the ${m.code} jar?` : `Reopen the ${m.code} jar?`} action="?/poolStatus" submit={m.status === 'active' ? 'Pause jar' : 'Reopen jar'} danger={m.status === 'active'} disabled={!can(m.status === 'active' ? 'reviewer' : 'manager')}>
		<p class="note">{m.status === 'active' ? `Nobody can swap ${m.code} until the jar is reopened.` : `People can swap ${m.code} again.`}</p>
		<input type="hidden" name="currency" value={m.code} />
		<input type="hidden" name="status" value={m.status === 'active' ? 'paused' : 'active'} />
		<label>Reason <input name="reason" maxlength="500" required={m.status === 'active'} />{#if m.status !== 'active'}<span class="hint">Optional</span>{/if}</label>
	</FormModal>
{/if}

<style>
	.why {
		display: block;
	}
	.why::first-letter {
		text-transform: uppercase;
	}
</style>
