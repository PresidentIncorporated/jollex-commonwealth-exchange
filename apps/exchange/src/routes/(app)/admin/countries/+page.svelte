<script lang="ts">
	import { enhance } from '$app/forms';
	import { TIER_RULES, type Tier } from '@jex/core';
	import { cwu, tierLabel } from '$lib/format';

	let { data, form } = $props();
	const ex = $derived(data.exchange);
	const link = $derived(new Map(data.links.map((l) => [l.code, l])));
	const testCountries = $derived(ex.nations.filter((n) => n.is_sandbox));
	let rmCode = $state('');
	let rmConfirm = $state('');
	const hostedNoBank = $derived(ex.nations.filter((n) => n.membership === 'hosted' && n.currency && !n.has_bank));

	// Prefill the add-country form from an approved application.
	let pick = $state('');
	let nation = $state({ code: '', name: '', membership: 'connected', currency_code: '', currency_name: '', symbol: '', decimals: '2', rep_email: '' });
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
	let editBox = $state<HTMLElement>();
	function startEdit(n: (typeof ex.nations)[number]) {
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
		requestAnimationFrame(() => editBox?.scrollIntoView({ behavior: 'smooth', block: 'start' }));
	}
	const lock = $derived(edit ? data.locks[edit.code] : undefined);
	// The edit form closes itself once a save worked.
	$effect(() => {
		if (msg('edit')?.ok) edit = null;
	});

	let busy = $state('');
	const submit = (name: string) => () => {
		busy = name;
		return async ({ update }: { update: (o?: { reset?: boolean }) => Promise<void> }) => {
			await update({ reset: false });
			busy = '';
		};
	};
	// Reads the country and direction from the submitted form: use:enhance keeps the callback it got at mount.
	const confirmFlip = ({ formData, cancel }: { formData: FormData; cancel: () => void }) => {
		const name = String(formData.get('name'));
		const q =
			formData.get('on') === 'true'
				? `Mark ${name} as a test country? It will be hidden from the public site and the API.`
				: `Make ${name} live? It will show on the public site and in the API, with its jar and figures.`;
		if (!confirm(q)) return cancel();
		return submit('sandbox')();
	};
	// Someone can be both a representative and the hosted bank's governor: list them once.
	const people = (reps: string[], governors: string[]) =>
		[...new Set([...reps, ...governors])].map((e) => (governors.includes(e) ? `${e} (governor)` : e)).join(', ');
	const msg = (name: string) => (form && 'form' in form && form.form === name ? form : null);
	const TIERS: Tier[] = ['probation', 'member', 'trusted', 'suspended'];
	const LINK = { none: 'Not connected', unverified: 'Not tested', verified: 'Connected', failed: 'Test failed', hosted: 'Hosted', not_set_up: 'Bank not set up' } as const;
</script>

<svelte:head><title>Countries · Exchange admin · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Countries</h1>
		<p class="lede">Add member countries, give them representatives, change their level and whether they're a test country. A country's representative connects its central bank under <b>Your country</b>.</p>

		{#if msg('sandbox')?.error}<p class="error">{msg('sandbox')?.error}</p>{/if}
		{#if msg('sandbox')?.ok}<p class="ok">{msg('sandbox')?.ok}</p>{/if}
		<div class="scroll tbl">
			<table>
				<thead><tr><th>Country</th><th>Bank</th><th>Level</th><th>Currency</th><th>Representatives</th></tr></thead>
				<tbody>
					{#each ex.nations as n}
						{@const l = link.get(n.code)}
						<tr>
							<td>
								<a href="/country/{n.code}"><b>{n.code}</b> {n.name}</a>{#if n.is_sandbox}{' '}<span class="pill warn">Test</span>{:else} <span class="pill good">Live</span>{/if}
								<form class="flip" method="POST" action="?/setSandbox" use:enhance={confirmFlip}>
									<button type="button" class="btn ghost sm" onclick={() => startEdit(n)}>Edit</button>
									<input type="hidden" name="nation" value={n.code} />
									<input type="hidden" name="name" value={n.name} />
									<button class="btn ghost sm" name="on" value={String(!n.is_sandbox)} disabled={busy === 'sandbox' || (!n.is_sandbox && n.jar_traded)} title={!n.is_sandbox && n.jar_traded ? 'Its jar has been traded. Restore it to its set size first (Jars).' : undefined}>{n.is_sandbox ? 'Make live' : 'Mark as test'}</button>
								</form>
							</td>
							<td>
								<span class="pill" class:good={l?.link_status === 'verified' || l?.link_status === 'hosted'} class:warn={l?.link_status === 'failed'} class:plain={!l || ['none', 'unverified', 'not_set_up'].includes(l.link_status)}>{LINK[l?.link_status ?? 'none']}</span>
								{#if n.membership === 'hosted' && n.has_bank}<br /><a class="note" href="/bank/{n.code.toLowerCase()}">Open bank</a>{/if}
								{#if l?.bank_name}<br /><span class="note">{l.bank_name}</span>{/if}
							</td>
							<td><span class="pill" class:warn={n.tier === 'suspended' || n.tier === 'probation'}>{tierLabel(n.tier)}</span>{#if n.suspension_reason}<br /><span class="note">{n.suspension_reason}</span>{/if}</td>
							<td>{#if n.currency}{n.currency.symbol} {n.currency.code} <span class="note">· {n.currency.decimals} dp</span>{:else}<span class="note">None</span>{/if}</td>
							<td class="note">{people(l?.reps ?? [], n.governors) || '–'}</td>
						</tr>
					{:else}
						<tr><td colspan="5" class="note">No countries yet. Add the first one below.</td></tr>
					{/each}
				</tbody>
			</table>
		</div>

		{#if msg('edit')?.ok}<p class="ok">{msg('edit')?.ok}</p>{/if}
		{#if edit}
			<div class="card edit" bind:this={editBox}>
				<h2>Edit {edit.code} {edit.name}</h2>
				<p class="note">The country code can't change. {lock?.currency_locked
						? `The currency code, decimal places and banking are locked because ${lock.currency_locked}.`
						: 'No money has moved in its currency yet, so everything below can still change.'}</p>
				<form class="form" method="POST" action="?/editNation" use:enhance={submit('edit')}>
					<input type="hidden" name="nation" value={edit.code} />
					<div class="row">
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
					</div>
					{#if edit.hasCurrency}
						<div class="row">
							<label>Currency code <input name="currency_code" bind:value={edit.currency_code} required maxlength="4" pattern={'[A-Za-z]{3,4}'} readonly={!!lock?.currency_locked} /></label>
							<label>Currency name <input name="currency_name" bind:value={edit.currency_name} required minlength="2" maxlength="120" /></label>
						</div>
						<div class="row">
							<label>Symbol <input name="symbol" bind:value={edit.symbol} required maxlength="4" /></label>
							<label>Decimal places <input name="decimals" type="number" min="0" max="6" bind:value={edit.decimals} required readonly={!!lock?.currency_locked} /><span class="hint">Must match what its bank uses (the Jollar Central Bank uses 0).</span></label>
						</div>
					{/if}
					{#if msg('edit')?.error}<p class="error">{msg('edit')?.error}</p>{/if}
					<div class="row">
						<button class="btn" disabled={busy === 'edit'}>Save changes</button>
						<button type="button" class="btn ghost" onclick={() => (edit = null)}>Cancel</button>
					</div>
				</form>
			</div>
		{/if}

		<h2 class="sec">Tools</h2>
		<div class="tools">
			<div class="card">
				<h2>Add a country</h2>
				<p class="note">Adds the country and its currency at the Member level. The currency must match what its bank reports, including decimal places.</p>
				{#if ex.approved_applications.length}
					<label class="pick">
						Fill in from an approved application
						<select bind:value={pick} onchange={prefill}>
							<option value="">Choose…</option>
							{#each ex.approved_applications as a}<option value={a.id}>{a.country_name} ({a.currency_code})</option>{/each}
						</select>
					</label>
				{/if}
				<form class="form" method="POST" action="?/addNation" use:enhance={submit('nation')}>
					<div class="row">
						<label>Country code <input name="code" bind:value={nation.code} required maxlength="2" pattern={'[A-Za-z]{2}'} placeholder="JL" /><span class="hint">2 letters</span></label>
						<label>Country name <input name="name" bind:value={nation.name} required maxlength="120" /></label>
					</div>
					<div class="row">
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
					</div>
					<div class="row">
						<label>Currency code <input name="currency_code" bind:value={nation.currency_code} required maxlength="4" pattern={'[A-Za-z]{3,4}'} placeholder="JFJ" /></label>
						<label>Currency name <input name="currency_name" bind:value={nation.currency_name} required maxlength="120" /></label>
					</div>
					<div class="row">
						<label>Symbol <input name="symbol" bind:value={nation.symbol} required maxlength="4" /></label>
						<label>Decimal places <input name="decimals" type="number" min="0" max="6" bind:value={nation.decimals} required /></label>
					</div>
					<label>Representative's email <input name="rep_email" type="email" bind:value={nation.rep_email} /><span class="hint">Optional. They need a JEX login; they manage the country under Your country.</span></label>
					<label class="check"><input type="checkbox" name="is_sandbox" /> Test country (hidden from the public site and the API)</label>
					{#if msg('nation')?.error}<p class="error">{msg('nation')?.error}</p>{/if}
					{#if msg('nation')?.ok}<p class="ok">{msg('nation')?.ok}</p>{/if}
					<div class="row"><button class="btn" disabled={busy === 'nation'}>Add country</button></div>
				</form>
			</div>

			<div class="card">
				<h2>Representatives</h2>
				<p class="note">People who manage a country on JEX: connect its bank, make API keys, see its statements. They need a JEX login.</p>
				{#if ex.nations.length === 0}
					<p class="note">Add a country first.</p>
				{:else}
					<form class="form" method="POST" action="?/setRep" use:enhance={submit('rep')}>
						<div class="row">
							<label>
								Country
								<select name="nation" required>
									{#each ex.nations as n}<option value={n.code}>{n.name}</option>{/each}
								</select>
							</label>
							<label>Email <input name="email" type="email" required /></label>
						</div>
						{#if msg('rep')?.error}<p class="error">{msg('rep')?.error}</p>{/if}
						{#if msg('rep')?.ok}<p class="ok">{msg('rep')?.ok}</p>{/if}
						<div class="row">
							<button class="btn" name="on" value="true" disabled={busy === 'rep'}>Add</button>
							<button class="btn ghost" name="on" value="false" disabled={busy === 'rep'}>Remove</button>
						</div>
					</form>
				{/if}

				<h2 style="margin-top:28px">Change a level</h2>
				<p class="note">The level sets the trading limit: {TIERS.filter((t) => t !== 'suspended').map((t) => `${tierLabel(t)} ${cwu(TIER_RULES[t].tradingLimit, 0)}`).join(', ')} CWU.</p>
				{#if ex.nations.length}
					<form class="form" method="POST" action="?/setTier" use:enhance={submit('tier')}>
						<div class="row">
							<label>
								Country
								<select name="nation" required>
									{#each ex.nations as n}<option value={n.code}>{n.name} ({tierLabel(n.tier)})</option>{/each}
								</select>
							</label>
							<label>
								New level
								<select name="tier">
									{#each TIERS as t}<option value={t}>{tierLabel(t)}</option>{/each}
								</select>
							</label>
						</div>
						<label>Reason <input name="reason" maxlength="500" /><span class="hint">Needed when suspending</span></label>
						{#if msg('tier')?.error}<p class="error">{msg('tier')?.error}</p>{/if}
						{#if msg('tier')?.ok}<p class="ok">{msg('tier')?.ok}</p>{/if}
						<div class="row"><button class="btn ghost" disabled={busy === 'tier'}>Save</button></div>
					</form>
				{/if}
			</div>

			<div class="card">
				<h2>Remove a test country</h2>
				<p class="note">Deletes a test country and everything it has: currency, jar and its ledger entries, bank link, keys, statements, representatives and hosted bank. CWU in its jar goes back to the Reserve. Live countries can't be removed. This can't be undone.</p>
				{#if testCountries.length === 0}
					<p class="note">There are no test countries.</p>
				{:else}
					<form class="form" method="POST" action="?/remove" use:enhance={submit('remove')}>
						<div class="row">
							<label>
								Country
								<select name="nation" bind:value={rmCode} required>
									<option value="">Choose…</option>
									{#each testCountries as n}<option value={n.code}>{n.name} ({n.code})</option>{/each}
								</select>
							</label>
							<label>Type its code to confirm <input name="confirm" bind:value={rmConfirm} required maxlength="2" autocomplete="off" /></label>
						</div>
						{#if msg('remove')?.error}<p class="error">{msg('remove')?.error}</p>{/if}
						{#if msg('remove')?.ok}<p class="ok">{msg('remove')?.ok}</p>{/if}
						<div class="row"><button class="btn danger" disabled={busy === 'remove' || !rmCode || rmConfirm.trim().toUpperCase() !== rmCode}>Remove for good</button></div>
					</form>
				{/if}
			</div>

			{#if hostedNoBank.length}
				<div class="card">
					<h2>Set up a hosted bank</h2>
					<p class="note">Creates the bank's main accounts and makes someone its governor. They need a JEX login first.</p>
					<form class="form" method="POST" action="?/setupBank" use:enhance={submit('bank')}>
						<div class="row">
							<label>
								Country
								<select name="nation" required>
									{#each hostedNoBank as n}<option value={n.code}>{n.name}</option>{/each}
								</select>
							</label>
							<label>Governor's email <input name="governor" type="email" required /></label>
						</div>
						{#if msg('bank')?.error}<p class="error">{msg('bank')?.error}</p>{/if}
						{#if msg('bank')?.ok}<p class="ok">{msg('bank')?.ok}</p>{/if}
						<div class="row"><button class="btn" disabled={busy === 'bank'}>Set up bank</button></div>
					</form>
				</div>
			{/if}
		</div>
	</div>
</section>

<style>
	.pick {
		display: grid;
		gap: 4px;
		font-weight: 600;
		font-size: 15px;
		margin: 14px 0 4px;
	}
	.pick select {
		min-height: 44px;
		padding: 10px 12px;
		border: 1px solid var(--line);
		border-radius: 8px;
		background: var(--bg);
		color: var(--ink);
		font: 16px/1.4 Inter, sans-serif;
	}
	.flip {
		display: flex;
		gap: 6px;
		margin-top: 6px;
	}
	.edit {
		margin-top: 20px;
		max-width: 760px;
		scroll-margin-top: 90px;
	}
	.sm {
		min-height: 0 !important;
		padding: 3px 10px !important;
		font-size: 12px !important;
	}
	.danger {
		background: var(--down) !important;
		border-color: var(--down) !important;
		color: #fff !important;
	}
	.check {
		display: flex !important;
		gap: 8px;
		align-items: center;
		font-weight: 500 !important;
	}
	.check input {
		width: auto !important;
		min-height: 0 !important;
	}
</style>
