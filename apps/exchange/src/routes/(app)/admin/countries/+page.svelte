<script lang="ts">
	import { page } from '$app/state';
	import { hasLevel, type AdminLevel } from '$lib/adminLevel';
	import FormModal from '$lib/components/FormModal.svelte';
	import { TIER_RULES, type Tier } from '@jex/core';
	import { cwu, tierLabel } from '$lib/format';

	let { data } = $props();
	const can = (need: AdminLevel) => hasLevel(page.data.user?.admin_level, need);
	const ex = $derived(data.exchange);
	const link = $derived(new Map(data.links.map((l) => [l.code, l])));
	// Which pop-up is open, and the country it's about.
	let modal = $state<'' | 'add' | 'edit' | 'tier' | 'flip' | 'bank' | 'remove'>('');
	let sel = $state<Nation | null>(null);
	type Nation = (typeof ex.nations)[number];
	function show(m: typeof modal, n: Nation) {
		sel = n;
		rmConfirm = '';
		newTier = n.tier;
		modal = m;
	}
	const close = () => (modal = '');
	let newTier = $state<Tier>('member');
	let rmConfirm = $state('');

	// Prefill the add-country form from an approved application.
	let pick = $state('');
	const blank = () => ({ code: '', name: '', membership: 'connected', currency_code: '', currency_name: '', symbol: '', decimals: '2', rep_email: '' });
	let nation = $state(blank());
	function startAdd() {
		nation = blank();
		pick = '';
		modal = 'add';
	}
	function prefill() {
		const a = ex.approved_applications.find((x) => x.id === pick);
		if (!a) return;
		nation = {
			...nation,
			name: a.country_name,
			membership: a.bank_mode === 'hosted' ? 'hosted' : 'connected',
			currency_code: a.currency_code,
			currency_name: a.currency_name,
			rep_email: a.contact_email
		};
	}

	// Edit an existing country (opened from its row).
	type Edit = { code: string; name: string; membership: string; currency_code: string; currency_name: string; symbol: string; decimals: string; hasCurrency: boolean };
	let edit = $state<Edit | null>(null);
	function startEdit(n: Nation) {
		edit = {
			code: n.code,
			name: n.name,
			membership: n.membership,
			currency_code: n.currency?.code ?? '',
			currency_name: n.currency?.name ?? '',
			symbol: n.currency?.symbol ?? '',
			decimals: String(n.currency?.decimals ?? 2),
			hasCurrency: !!n.currency
		};
		modal = 'edit';
	}
	const lock = $derived(edit ? data.locks[edit.code] : undefined);
	// Someone can be both a representative and the hosted bank's governor: list them once.
	const people = (reps: string[], governors: string[]) =>
		[...new Set([...reps, ...governors])].map((e) => (governors.includes(e) ? `${e} (governor)` : e)).join(', ');
	const TIERS: Tier[] = ['probation', 'member', 'trusted', 'suspended'];
	const LINK = { none: 'Not connected', unverified: 'Not tested', verified: 'Connected', failed: 'Test failed', hosted: 'Hosted', not_set_up: 'Bank not set up' } as const;
</script>

<svelte:head><title>Countries · Exchange admin · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<div class="top">
			<h1>Countries</h1>
			<button class="btn" type="button" disabled={!can('manager')} onclick={startAdd}>Add country</button>
		</div>
		<p class="lede">Member countries, who runs them (<b>People</b>), their level and whether they're a test country. A country's representative connects its central bank under <b>Your country</b>.</p>

		<div class="scroll tbl">
			<table>
				<thead><tr><th>Country</th><th>Bank</th><th>Level</th><th>Currency</th><th>Representatives</th></tr></thead>
				<tbody>
					{#each ex.nations as n}
						{@const l = link.get(n.code)}
						<tr>
							<td>
								<a href="/country/{n.code}"><b>{n.code}</b> {n.name}</a>{' '}{#if n.is_sandbox}<span class="pill warn">Test</span>{:else}<span class="pill good">Live</span>{/if}
								<div class="acts">
									<button type="button" class="btn ghost sm" disabled={!can('manager')} onclick={() => startEdit(n)}>Edit</button>
									<a class="btn ghost sm" href="/country/{n.code}#people">People</a>
									<button type="button" class="btn ghost sm" disabled={!can('manager') || (!n.is_sandbox && n.jar_traded)} title={!n.is_sandbox && n.jar_traded ? 'Its jar has been traded. Restore it to its set size first (Jars).' : undefined} onclick={() => show('flip', n)}>{n.is_sandbox ? 'Make live' : 'Mark as test'}</button>
									{#if n.is_sandbox}<button type="button" class="btn ghost sm" disabled={!can('director')} onclick={() => show('remove', n)}>Remove</button>{/if}
								</div>
							</td>
							<td>
								<span class="pill" class:good={l?.link_status === 'verified' || l?.link_status === 'hosted'} class:warn={l?.link_status === 'failed'} class:plain={!l || ['none', 'unverified', 'not_set_up'].includes(l.link_status)}>{LINK[l?.link_status ?? 'none']}</span>
								{#if n.membership === 'hosted' && n.has_bank}<br /><a class="note" href="/bank/{n.code.toLowerCase()}">Open bank</a>{/if}
								{#if n.membership === 'hosted' && n.currency && !n.has_bank}<div class="acts"><button type="button" class="btn ghost sm" disabled={!can('manager')} onclick={() => show('bank', n)}>Set up bank</button></div>{/if}
								{#if l?.bank_name}<br /><span class="note">{l.bank_name}</span>{/if}
							</td>
							<td><span class="pill" class:warn={n.tier === 'suspended' || n.tier === 'probation'}>{tierLabel(n.tier)}</span>{#if n.suspension_reason}<br /><span class="note">{n.suspension_reason}</span>{/if}<div class="acts"><button type="button" class="btn ghost sm" disabled={!can('manager')} onclick={() => show('tier', n)}>Change</button></div></td>
							<td>{#if n.currency}{n.currency.symbol} {n.currency.code} <span class="note">· {n.currency.decimals} dp</span>{:else}<span class="note">None</span>{/if}</td>
							<td class="note">{people(l?.reps ?? [], n.governors) || '–'}</td>
						</tr>
					{:else}
						<tr><td colspan="5" class="note">No countries yet. Add the first one with the button above.</td></tr>
					{/each}
				</tbody>
			</table>
		</div>
	</div>
</section>

<FormModal open={modal === 'add'} onclose={close} wide title="Add a country" action="?/addNation" submit="Add country" disabled={!can('manager')}>
	<p class="note">The currency must match what the country's bank reports, including decimal places.</p>
	{#if ex.approved_applications.length}
		<label>
			Fill in from an approved application
			<select bind:value={pick} onchange={prefill}>
				<option value="">Choose…</option>
				{#each ex.approved_applications as a}<option value={a.id}>{a.country_name} ({a.currency_code})</option>{/each}
			</select>
		</label>
	{/if}
	<div class="two">
		<label>Country code <input name="code" bind:value={nation.code} required minlength="2" maxlength="5" pattern={'[A-Za-z]{2,5}'} placeholder="JL" /><span class="hint">2 to 5 letters. It can't be changed later.</span></label>
		<label>Country name <input name="name" bind:value={nation.name} required minlength="2" maxlength="120" /></label>
		<label>
			Banking
			<select name="membership" bind:value={nation.membership}>
				<option value="connected">Connected (own central bank)</option>
				<option value="hosted">Hosted on JEX</option>
			</select>
		</label>
		<label>
			Level
			<select name="tier">
				<option value="member">Member</option>
				<option value="probation">Probation</option>
				<option value="trusted">Trusted</option>
			</select>
		</label>
		<label>Currency code <input name="currency_code" bind:value={nation.currency_code} required maxlength="4" pattern={'[A-Za-z]{3,4}'} placeholder="JFJ" /></label>
		<label>Currency name <input name="currency_name" bind:value={nation.currency_name} required maxlength="120" /></label>
		<label>Symbol <input name="symbol" bind:value={nation.symbol} required maxlength="4" /></label>
		<label>Decimal places <input name="decimals" type="number" min="0" max="6" bind:value={nation.decimals} required /></label>
	</div>
	<label>Representative's email <input name="rep_email" type="email" bind:value={nation.rep_email} /><span class="hint">Optional. They need a JEX login; they manage the country under Your country.</span></label>
	<label class="check"><input type="checkbox" name="is_sandbox" /> Test country (hidden from the public site and the API)</label>
</FormModal>

<FormModal open={modal === 'edit'} onclose={close} wide title="Edit {edit?.name ?? ''}" action="?/editNation" submit="Save changes" disabled={!can('manager')}>
	{#if edit}
		<p class="note">The country code ({edit.code}) can't change. {lock?.currency_locked
				? `The currency code, decimal places and banking are locked because ${lock.currency_locked}.`
				: 'No money has moved in its currency yet, so everything here can still change.'}</p>
		<input type="hidden" name="nation" value={edit.code} />
		<div class="two">
			<label>Country name <input name="name" bind:value={edit.name} required minlength="2" maxlength="120" /></label>
			<label>
				Banking
				<select name="membership" bind:value={edit.membership} disabled={!!lock?.currency_locked}>
					<option value="connected">Connected (own central bank)</option>
					<option value="hosted">Hosted on JEX</option>
				</select>
				{#if lock?.currency_locked}<input type="hidden" name="membership" value={edit.membership} />{/if}
				{#if lock?.bank_set_up && edit.membership === 'hosted'}<span class="hint">Its hosted bank is set up, so it can't switch to connected.</span>{/if}
			</label>
			{#if edit.hasCurrency}
				<label>Currency code <input name="currency_code" bind:value={edit.currency_code} required maxlength="4" pattern={'[A-Za-z]{3,4}'} readonly={!!lock?.currency_locked} /></label>
				<label>Currency name <input name="currency_name" bind:value={edit.currency_name} required minlength="2" maxlength="120" /></label>
				<label>Symbol <input name="symbol" bind:value={edit.symbol} required maxlength="4" /></label>
				<label>Decimal places <input name="decimals" type="number" min="0" max="6" bind:value={edit.decimals} required readonly={!!lock?.currency_locked} /><span class="hint">Must match what its bank uses.</span></label>
			{/if}
		</div>
	{/if}
</FormModal>

{#if sel}
	<FormModal open={modal === 'tier'} onclose={close} title="Change {sel.name}'s level" action="?/setTier" submit="Save level" danger={newTier === 'suspended'} disabled={!can('manager') || newTier === sel.tier}>
		<p class="note">The level sets the trading limit: {TIERS.filter((t) => t !== 'suspended').map((t) => `${tierLabel(t)} ${cwu(TIER_RULES[t].tradingLimit, 0)}`).join(', ')} CWU.</p>
		<input type="hidden" name="nation" value={sel.code} />
		<label>
			Level
			<select name="tier" bind:value={newTier}>
				{#each TIERS as t}<option value={t}>{tierLabel(t)}{t === sel.tier ? ' (now)' : ''}</option>{/each}
			</select>
		</label>
		<label>Reason <input name="reason" maxlength="500" required={newTier === 'suspended'} />{#if newTier !== 'suspended'}<span class="hint">Optional. Needed when suspending.</span>{/if}</label>
	</FormModal>

	<FormModal open={modal === 'flip'} onclose={close} title={sel.is_sandbox ? `Make ${sel.name} live?` : `Mark ${sel.name} as a test country?`} action="?/setSandbox" submit={sel.is_sandbox ? 'Make live' : 'Mark as test'} disabled={!can('manager')}>
		<p>{sel.is_sandbox ? 'It will show on the public site and in the API, with its jar and figures.' : 'It will be hidden from the public site and the API.'}</p>
		<input type="hidden" name="nation" value={sel.code} />
		<input type="hidden" name="on" value={String(!sel.is_sandbox)} />
	</FormModal>

	<FormModal open={modal === 'bank'} onclose={close} title="Set up {sel.name}'s bank" action="?/setupBank" submit="Set up bank" busyLabel="Setting up…" disabled={!can('manager')}>
		<p class="note">Creates the bank's main accounts and makes someone its governor.</p>
		<input type="hidden" name="nation" value={sel.code} />
		<label>Governor's email <input name="governor" type="email" required /><span class="hint">They need a JEX login first.</span></label>
	</FormModal>

	<FormModal open={modal === 'remove'} onclose={close} title="Remove {sel.name}?" action="?/remove" submit="Remove for good" busyLabel="Removing…" danger disabled={!can('director') || rmConfirm.trim().toUpperCase() !== sel.code}>
		<p>This deletes everything it has: currency, jar and its ledger entries, bank link, keys, statements, representatives and hosted bank. CWU in its jar goes back to the Reserve. <b>This can't be undone.</b></p>
		<input type="hidden" name="nation" value={sel.code} />
		<label>Type {sel.code} to confirm <input name="confirm" bind:value={rmConfirm} required maxlength="5" autocomplete="off" /></label>
	</FormModal>
{/if}
