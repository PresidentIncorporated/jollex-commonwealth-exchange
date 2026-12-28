<script lang="ts">
	import { enhance } from '$app/forms';
	import { page } from '$app/state';
	import FormModal from '$lib/components/FormModal.svelte';
	import NewKeyModal from '$lib/components/NewKeyModal.svelte';
	import { TIER_RULES } from '@jex/core';
	import { cwu, date, formatUnits, tierLabel } from '$lib/format';
	import { countrySteps } from '$lib/country';

	let { data, form } = $props();
	const c = $derived(data.c);
	const steps = $derived(countrySteps(c));
	const next = $derived(steps.find((s) => !s.done));
	const dec = $derived(c.currency?.decimals ?? 2);
	const money = (minor: string | null | undefined) => (minor == null ? '–' : `${formatUnits(minor, dec, dec)} ${c.currency?.code ?? ''}`);
	const when = (iso: string) =>
		new Date(iso).toLocaleString('en-GB', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit', timeZone: 'UTC' }) + ' UTC';
	const msg = (name: string) => (form && 'form' in form && form.form === name ? form : null);
	const checks = $derived((msg('link') as { checks?: { name: string; ok: boolean; detail: string }[] } | null)?.checks ?? c.link?.last_check ?? []);
	const STATUS = { unverified: 'Not tested', verified: 'Connected', failed: 'Test failed' } as const;
	const people = $derived(data.people);
	let modal = $state<'' | 'flip' | 'link' | 'bank' | 'site' | 'logo' | 'unlogo' | 'key' | 'rep' | 'governor'>('');
	const close = () => (modal = '');
	let newKey = $state('');
	let revoke = $state<(typeof c.keys)[number] | null>(null);
	// Changes to who is in charge ask first.
	type Ask = { title: string; text: string; action: string; submit: string; id: string; self?: boolean; danger?: boolean };
	let ask = $state<Ask | null>(null);
	let busy = $state('');
	const submit = (name: string) => () => {
		busy = name;
		return async ({ update }: { update: (o?: { reset?: boolean }) => Promise<void> }) => {
			await update({ reset: false });
			busy = '';
		};
	};
	// A live country can't go back to test while its jar has trades outstanding.
	const traded = $derived(!!c.jar && !c.jar.at_set_size);
	const stale = $derived(!!c.link?.last_check_at && Date.now() - Date.parse(c.link.last_check_at) > 864e5);
	// Back from one-click connect (see ./connect/+server.ts).
	const connectMsg = $derived.by(() => {
		const r = page.url.searchParams.get('connect');
		const why = page.url.searchParams.get('why');
		const name = data.oneClick?.name ?? 'your bank';
		if (r === 'ok') return { good: true, text: `Connected to the ${name}: every check passed.` };
		if (r === 'tested') return { good: false, text: `Connected to the ${name}, but the connection test failed${why ? `: ${why}` : '. See the checks below.'}` };
		if (r === 'cancelled') return { good: false, text: 'The bank didn\'t authorize the connection. Nothing was changed.' };
		if (r === 'failed') return { good: false, text: why ?? 'The connection didn\'t go through. Try again.' };
		return null;
	});
</script>

<svelte:head><title>{c.name} · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<div class="head">
			<span class="flag">{#if c.logo_v && c.currency}<img src="/logo/{c.currency.code}?v={c.logo_v}" alt="" />{:else}{c.code}{/if}</span>
			<div>
				<h1>{c.name}</h1>
				<p class="note">
					{c.currency ? `${c.currency.name} (${c.currency.code})` : 'No currency yet'} · {tierLabel(c.tier)} level ·
					{c.membership === 'hosted' ? 'Hosted bank on JEX' : 'Own central bank'}
					{#if c.is_sandbox}{' '}<span class="pill warn">Test</span>{/if}
				</p>
			</div>
			{#if c.jar}<a class="btn ghost" href="/exchange/{c.currency?.code}">View market</a>{/if}
		</div>
		{#if data.user?.is_admin && people.can_manage}
			<div class="mode" class:test={c.is_sandbox}>
				<span>
					{#if c.is_sandbox}<b>Test country.</b> Hidden from the public site and the API.{:else}<b>Live.</b> Shown on the public site and in the API.{#if traded}{' '}Its jar has been traded, so it can't go back to test until the jar is restored to its set size.{/if}{/if}
				</span>
				<button type="button" class="btn {c.is_sandbox ? '' : 'ghost'}" onclick={() => (modal = 'flip')} disabled={(!c.is_sandbox && traded)} title={!c.is_sandbox && traded ? 'The jar has been traded. Restore it to its set size first (Admin → Jars).' : undefined}>{c.is_sandbox ? 'Make live' : 'Mark as test'}</button>
			</div>
		{/if}
		{#if c.suspension_reason}<p class="error">Suspended: {c.suspension_reason}</p>{/if}

		<ol class="stepper" aria-label="Listing progress">
			{#each steps as s, i}
				<li class:done={s.done} class:now={s === next}><span class="n">{s.done ? '✓' : i + 1}</span>{s.label}</li>
			{/each}
		</ol>

		{#if !people.can_manage}<p class="note">You can look at this country, but changing it needs the Manager level.</p>{/if}
		<fieldset class="bare" disabled={!people.can_manage}>
		<div class="grid">
			<div class="stack">
				{#if c.membership === 'connected'}
					<div class="panel" id="bank">
						<div class="ph">
							<h2>Central bank connection</h2>
							{#if c.link}<span class="pill" class:good={c.link.status === 'verified'} class:warn={c.link.status === 'failed'}>{STATUS[c.link.status]}</span>{/if}
						</div>
						<p class="note">
							JEX works with every central bank the same way: your bank serves the <b>JEX Bank Protocol (jex-bank/2)</b> and gives JEX an
							access key. JEX then reads its own account at your bank, sees payments into it, checks account numbers, and pays people out of it for swaps. It can't touch any other account.
							<a href="/developers#bank-protocol">What your bank needs</a>
						</p>

						{#if connectMsg}
							<p class={connectMsg.good ? 'ok' : 'error'} role="status">{connectMsg.text}</p>
						{/if}

						{#if data.oneClick && !c.link}
							<div class="oneclick">
								<form method="POST" action="?/connect">
									<button class="btn">Connect with the {data.oneClick.name}</button>
								</form>
								<p class="hint">You'll go to the {data.oneClick.name}'s console. Someone with finance access there clicks <b>Authorize</b>, and you come straight back here, connected and tested. No address or key to copy.</p>
							</div>
						{/if}

						{#if c.link}
							<dl class="facts">
								<dt>Bank address</dt><dd><code>{c.link.base_url}</code></dd>
								<dt>Access key</dt><dd><code>{c.link.key_hint}</code></dd>
								{#if c.link.bank_name}<dt>Bank</dt><dd>{c.link.bank_name}</dd>{/if}
								{#if c.link.jex_account_number}<dt>JEX's account</dt><dd><code>{c.link.jex_account_number}</code></dd>{/if}
								<dt>Last test</dt><dd>{c.link.last_check_at ? when(c.link.last_check_at) : 'Never'}{#if stale}{' '}<span class="pill warn">Over 24 hours ago</span>{/if}</dd>
							</dl>
							<div class="row">
								<form method="POST" action="?/test" use:enhance={submit('test')}>
									<button class="btn" disabled={busy === 'test'}>{busy === 'test' ? 'Testing…' : 'Test connection'}</button>
								</form>
								<button class="btn ghost" type="button" onclick={() => (modal = 'link')}>{data.oneClick ? 'Reconnect or change' : 'Change address or key'}</button>
							</div>
						{:else}
							<button class="btn {data.oneClick ? 'ghost' : ''}" type="button" onclick={() => (modal = 'link')}>{data.oneClick ? 'Enter the address and key instead' : 'Connect our bank'}</button>
						{/if}

						{#if msg('link')?.error}<p class="error" role="alert">{msg('link')?.error}</p>{/if}
						{#if msg('link')?.ok}<p class={(msg('link') as { passed?: boolean })?.passed ? 'ok' : 'error'} role="status">{msg('link')?.ok}</p>{/if}

						{#if checks.length}
							<ul class="checks" aria-label="Connection checks">
								{#each checks as ch}
									<li class:bad={!ch.ok}><span class="mark">{ch.ok ? '✓' : '✕'}</span><b>{ch.name}</b><span class="note">{ch.detail}</span></li>
								{/each}
							</ul>
						{/if}
					</div>
				{:else}
					<div class="panel">
						<div class="ph">
							<h2>Hosted bank</h2>
							<span class="pill" class:good={c.hosted_bank?.set_up} class:warn={!c.hosted_bank?.set_up}>{c.hosted_bank?.set_up ? 'Running' : 'Not set up'}</span>
						</div>
						{#if c.hosted_bank?.set_up}
							<dl class="facts">
								<dt>Address</dt><dd><a href="/bank/{c.code.toLowerCase()}"><code>{page.url.host}/bank/{c.code.toLowerCase()}</code></a></dd>
								<dt>JEX's account</dt><dd><code>{c.hosted_bank.jex_account_number}</code></dd>
								<dt>Balance</dt><dd class="num">{money(c.hosted_bank.jex_balance)}</dd>
							</dl>
							<p class="note">Your bank's website, customer banking and central bank console, run by JEX. Edit the website and its look in the console (Website, Branding). Sign in there with your JEX email and password.</p>
							<div class="row">
								<a class="btn" href="/bank/{c.code.toLowerCase()}">Open the website</a>
								<a class="btn ghost" href="/bank/{c.code.toLowerCase()}/console">Open the console</a>
							</div>
						{:else if !c.currency}
							<p class="note">The JEX team adds your currency first. Then you can set up your bank here.</p>
						{:else if !people.can_people}
							<p class="note">The lead representative sets up the bank here.</p>
						{:else}
							<p class="note">
								JEX runs a full central bank for {c.name}: a public website, online accounts for your citizens and a console for your staff.
								It lives at <code>{page.url.host}/bank/{c.code.toLowerCase()}</code> (your own web address can come later).
							</p>
							<button class="btn" type="button" onclick={() => (modal = 'bank')}>Set up our bank</button>
						{/if}
					</div>
				{/if}

				<div class="panel">
					<div class="ph"><h2>Listing</h2></div>
					{#if c.jar}
						<p>
							{#if c.jar.status === 'active'}<span class="pill good">Listed</span>{:else}<span class="pill warn">Paused</span>{/if}
							since {date(c.jar.opened_at)} · fee {(c.jar.fee_bps / 100).toFixed(2)}%
						</p>
						{#if c.jar.paused_reason}<p class="error">Paused: {c.jar.paused_reason}</p>{/if}
						<dl class="facts">
							<dt>{c.currency?.code} in the jar</dt><dd class="num">{money(c.jar.currency_reserve)}</dd>
							<dt>CWU in the jar</dt><dd class="num">{cwu(c.jar.cwu_reserve, 2)}</dd>
							<dt>Trading limit</dt><dd class="num">{cwu(TIER_RULES[c.tier].tradingLimit, 0)} CWU paid in</dd>
							{@render owed()}
						</dl>
					{:else if c.listing_blocker}
						<p class="note">Before {c.currency?.code ?? 'your currency'} can be listed:</p>
						<p class="block">{c.listing_blocker.charAt(0).toUpperCase() + c.listing_blocker.slice(1)}.</p>
					{:else}
						<p class="ok">Ready. The JEX team can open the {c.currency?.code} jar: it opens 1:1 with exactly the money in JEX's account (on top of what JEX's books already hold there).</p>
					{/if}
					{#snippet owed()}
						<dt>JEX's account should hold</dt><dd class="num">{money(c.expected_balance)} <span class="note">(what JEX's ledger owes)</span></dd>
						{#if c.membership === 'connected'}<dt>Your bank last reported</dt><dd class="num">{money(c.link?.last_balance)}</dd>{/if}
					{/snippet}
					{#if !c.jar}<dl class="facts">{@render owed()}</dl>{/if}
				</div>
			</div>

			<div class="stack">
				{#if c.membership === 'connected'}
					<div class="panel">
						<div class="ph"><h2>Bank website</h2></div>
						<p class="note">Your central bank's public website. The exchange and the Members page link to it so people can find your bank.</p>
						{#if data.bankWebsite}<p><a href={data.bankWebsite} target="_blank" rel="noopener">{data.bankWebsite}</a></p>{/if}
						<button class="btn ghost" type="button" onclick={() => (modal = 'site')}>{data.bankWebsite ? 'Change website' : 'Add website'}</button>
					</div>
				{/if}
				<div class="panel">
					<div class="ph"><h2>Currency picture</h2></div>
					{#if c.currency}
						<div class="logo">
							<span class="flag">{#if c.logo_v}<img src="/logo/{c.currency.code}?v={c.logo_v}" alt="{c.currency.code} picture" />{:else}{c.currency.symbol}{/if}</span>
							<p class="note">Shown next to {c.currency.code} on the markets and the ticker. A square PNG, JPEG, WebP or GIF, 256 KB at most.</p>
						</div>
						<div class="logoacts">
							<button class="btn ghost" type="button" onclick={() => (modal = 'logo')}>{c.logo_v ? 'Replace picture' : 'Upload picture'}</button>
							{#if c.logo_v}<button class="btn ghost" type="button" onclick={() => (modal = 'unlogo')}>Remove</button>{/if}
						</div>
					{:else}
						<p class="note">Add the currency first.</p>
					{/if}
				</div>

				<div class="panel">
					<div class="ph"><h2>API keys</h2><button class="btn ghost" type="button" onclick={() => (modal = 'key')}>New key</button></div>
					<p class="note">For your bank's server to call the <a href="/developers">JEX API</a> (your country's figures, balance statements). Keep keys on the server; only a hash is stored.</p>
					{#if c.keys.length}
						<table>
							<thead><tr><th>Name</th><th>Key</th><th>Last used</th><th></th></tr></thead>
							<tbody>
								{#each c.keys as k}
									<tr class:revoked={k.revoked_at}>
										<td>{k.label}<br /><span class="note">{date(k.created_at)}</span></td>
										<td><code>{k.prefix}…</code></td>
										<td class="note">{k.last_used_at ? when(k.last_used_at) : 'Never'}</td>
										<td class="n">
											{#if k.revoked_at}<span class="pill warn">Revoked</span>{:else}
												<button type="button" class="btn ghost" onclick={() => (revoke = k)}>Revoke</button>
											{/if}
										</td>
									</tr>
								{/each}
							</tbody>
						</table>
					{/if}
				</div>

				<div class="panel">
					<div class="ph"><h2>Balance statements</h2></div>
					<p class="note">What your bank says JEX's account holds, against JEX's ledger. Connection tests add one too.</p>
					{#if c.statements.length === 0}
						<p class="note"><b>None yet.</b></p>
					{:else}
						<table>
							<thead><tr><th>When</th><th class="n">Bank</th><th class="n">Ledger</th><th></th></tr></thead>
							<tbody>
								{#each c.statements as st}
									<tr>
										<td class="note">{when(st.received_at)}<br />{st.source === 'link_check' ? 'Connection test' : 'API'}</td>
										<td class="n num">{money(st.reported)}</td>
										<td class="n num">{money(st.expected)}</td>
										<td>{#if st.matches}<span class="pill good">Matches</span>{:else if BigInt(st.reported) > BigInt(st.expected)}<span class="pill plain">Extra</span>{:else}<span class="pill warn">Short</span>{/if}</td>
									</tr>
								{/each}
							</tbody>
						</table>
					{/if}
				</div>

				<div class="panel" id="people">
					<div class="ph"><h2>Representatives</h2>{#if people.can_people}<button class="btn ghost" type="button" onclick={() => (modal = 'rep')}>Add</button>{/if}</div>
					<p class="note">They manage {c.name} on JEX: its bank connection, API keys and statements. The <b>lead representative</b> also decides who the others are, and hands the lead over when {c.name}'s leadership changes.</p>
					<ul class="ppl">
						{#each people.reps as r (r.id)}
							<li>
								<span class="em">{r.email}{#if r.you}{' '}(you){/if}{#if r.lead}{' '}<span class="pill good">Lead</span>{/if}</span>
								{#if people.can_lead && !r.lead}
									<button type="button" class="btn ghost" onclick={() => (ask = { title: 'Hand over the lead?', text: `${r.email} becomes the lead representative of ${c.name} and decides who else represents it.`, action: '?/handOver', submit: 'Make lead', id: r.id })}>Make lead</button>
								{/if}
								{#if (people.can_people || r.you) && !r.lead}
									<button type="button" class="btn ghost" onclick={() => (ask = { title: r.you ? 'Step down?' : 'Remove this representative?', text: r.you ? `You will no longer represent ${c.name} on JEX.` : `${r.email} will no longer represent ${c.name} on JEX.`, action: '?/removeRep', submit: r.you ? 'Step down' : 'Remove', id: r.id, self: r.you && !data.user?.is_admin, danger: true })}>{r.you ? 'Step down' : 'Remove'}</button>
								{:else if r.lead && data.user?.is_admin && people.can_lead && people.reps.length === 1}
									<button type="button" class="btn ghost" onclick={() => (ask = { title: 'Remove this representative?', text: `${r.email} is the only one. ${c.name} will have no representative.`, action: '?/removeRep', submit: 'Remove', id: r.id, danger: true })}>Remove</button>
								{/if}
							</li>
						{:else}<li class="note">None yet.</li>{/each}
					</ul>
					{#if people.has_bank}
						<div class="ph gov"><h2>Bank governors</h2>{#if people.can_lead}<button class="btn ghost" type="button" onclick={() => (modal = 'governor')}>Add</button>{/if}</div>
						<p class="note">They run {c.name}'s hosted bank, including its money supply. Officers and viewers are added in the bank's console, under Staff.</p>
						<ul class="ppl">
							{#each people.governors as g (g.id)}
								<li>
									<span class="em">{g.email}{#if g.you}{' '}(you){/if}</span>
									{#if people.can_lead && people.governors.length > 1}
										<button type="button" class="btn ghost" onclick={() => (ask = { title: 'Remove this governor?', text: `${g.email} loses access to the bank's console.`, action: '?/removeGovernor', submit: 'Remove', id: g.id, danger: true })}>Remove</button>
									{/if}
								</li>
							{/each}
						</ul>
						{#if people.can_lead && people.governors.length === 1}<p class="hint">To replace the governor, add the new one first.</p>{/if}
					{/if}
				</div>
			</div>
		</div>
		</fieldset>
	</div>
</section>

<FormModal open={modal === 'flip'} onclose={close} title={c.is_sandbox ? `Make ${c.name} live?` : `Mark ${c.name} as a test country?`} action="?/setSandbox" submit={c.is_sandbox ? 'Make live' : 'Mark as test'}>
	<p>{c.is_sandbox ? 'It will show on the public site and in the API, with its jar and figures.' : 'It will be hidden from the public site and the API.'}</p>
	<input type="hidden" name="on" value={String(!c.is_sandbox)} />
</FormModal>

<FormModal open={modal === 'link'} onclose={close} title={c.link ? 'Change address or key' : 'Connect your central bank'} action="?/saveLink" submit="Save and test" busyLabel="Saving and testing…">
	<label>
		Bank address
		<input name="base_url" type="url" required maxlength="300" value={c.link?.base_url ?? ''} placeholder="https://" autocomplete="off" />
		<span class="hint">The address your bank gave you for JEX, ending in its version, e.g. <code>https://jcb.jollaria.org/jex/v1</code></span>
	</label>
	<label>
		Access key
		<input name="access_key" type="password" required minlength="16" maxlength="300" autocomplete="off" spellcheck="false" />
		<span class="hint">Created by your bank for JEX. It's stored for JEX's server only and never shown again.</span>
	</label>
</FormModal>

<FormModal open={modal === 'bank'} onclose={close} title="Set up {c.name}'s bank" action="?/setupBank" submit="Set up our bank" busyLabel="Setting up…">
	<label>
		First governor
		<input name="governor" type="email" maxlength="200" placeholder="You" />
		<span class="hint">The governor runs the bank: staff, money supply, website and branding. Leave empty to make it you.</span>
	</label>
</FormModal>

<FormModal open={modal === 'site'} onclose={close} title="Bank website" action="?/setBankWebsite" submit="Save">
	<label>Address <input name="bank_website" type="url" maxlength="300" placeholder="https://" value={data.bankWebsite ?? ''} autocomplete="off" /><span class="hint">Leave empty to remove the link.</span></label>
</FormModal>

<FormModal open={modal === 'logo'} onclose={close} title="{c.currency?.code ?? 'Currency'} picture" action="?/setLogo" enctype="multipart/form-data" submit="Upload" busyLabel="Uploading…">
	<label>Picture <input name="logo" type="file" accept="image/png,image/jpeg,image/webp,image/gif" required /><span class="hint">A square PNG, JPEG, WebP or GIF, 256 KB at most.</span></label>
</FormModal>

<FormModal open={modal === 'unlogo'} onclose={close} title="Remove the picture?" action="?/removeLogo" submit="Remove" danger>
	<p>{c.currency?.code} goes back to showing its symbol.</p>
</FormModal>

<FormModal open={modal === 'key'} onclose={close} title="New API key" action="?/issueKey" submit="Create key" busyLabel="Creating…" onsuccess={(d) => { newKey = String(d.key ?? ''); return true; }}>
	<label>Name <input name="label" required minlength="2" maxlength="80" placeholder="Central bank server" /></label>
</FormModal>
<NewKeyModal bind:key={newKey} />

<FormModal open={!!revoke} onclose={() => (revoke = null)} title="Revoke this key?" action="?/revokeKey" submit="Revoke key" busyLabel="Revoking…" danger>
	<p>Anything using <b>{revoke?.label}</b> stops working.</p>
	<input type="hidden" name="id" value={revoke?.id} />
</FormModal>

<FormModal open={modal === 'rep'} onclose={close} title="Add a representative" action="?/addRep" submit="Add" busyLabel="Adding…">
	<label>Their JEX login email <input name="email" type="email" required maxlength="200" />{#if people.reps.length === 0}<span class="hint">The first one becomes the lead.</span>{/if}</label>
</FormModal>

<FormModal open={modal === 'governor'} onclose={close} title="Add a governor" action="?/addGovernor" submit="Add" busyLabel="Adding…">
	<p class="note">They'll run {c.name}'s bank, including its money supply.</p>
	<label>Their login email <input name="email" type="email" required maxlength="200" /></label>
</FormModal>

{#if ask}
	<FormModal open onclose={() => (ask = null)} title={ask.title} action={ask.action} submit={ask.submit} danger={ask.danger}>
		<p>{ask.text}</p>
		<input type="hidden" name="id" value={ask.id} />
		{#if ask.self}<input type="hidden" name="self" value="1" />{/if}
	</FormModal>
{/if}

<style>
	.bare {
		border: 0;
		margin: 0;
		padding: 0;
		min-width: 0;
	}
	.bare:disabled :global(button) {
		opacity: 0.45;
		cursor: not-allowed;
	}
	#people {
		scroll-margin-top: 90px;
	}
	.gov {
		margin-top: 24px;
	}
	.ppl {
		list-style: none;
		margin: 12px 0;
		padding: 0;
	}
	.ppl li {
		display: flex;
		flex-wrap: wrap;
		gap: 8px;
		align-items: center;
		padding: 8px 0;
		border-bottom: 1px solid var(--line);
	}
	.ppl .em {
		flex: 1 1 180px;
		min-width: 0;
		overflow-wrap: anywhere;
	}
	.ppl .btn {
		min-height: 30px;
		padding: 0 10px;
		font-size: 13px;
	}
	.oneclick {
		margin: 0 0 12px;
	}
	.oneclick .hint {
		margin-top: 6px;
	}
	.mode {
		display: flex;
		align-items: center;
		justify-content: space-between;
		gap: 12px;
		flex-wrap: wrap;
		margin: 0 0 16px;
		padding: 10px 14px;
		border: 1px solid var(--line);
		border-radius: 10px;
		background: var(--panel);
		font-size: 14px;
	}
	.mode.test {
		border-color: color-mix(in srgb, var(--warn) 35%, var(--line));
		background: color-mix(in srgb, var(--warn) 6%, var(--bg));
	}
	.head {
		display: flex;
		align-items: center;
		gap: 14px;
		flex-wrap: wrap;
		margin-bottom: 20px;
	}
	.head > div {
		flex: 1 1 260px;
	}
	.head h1,
	.head p {
		margin: 0;
	}
	.flag img {
		width: 100%;
		height: 100%;
		object-fit: cover;
	}
	.logo {
		display: flex;
		gap: 14px;
		align-items: center;
	}
	.logo p {
		margin: 0;
	}
	.logoacts {
		display: flex;
		gap: 8px;
		flex-wrap: wrap;
		align-items: center;
		margin-top: 14px;
	}
	.panel :global(dl.facts:not(:last-child)) {
		margin-bottom: 12px;
	}
	.panel > :global(:last-child) {
		margin-bottom: 0;
	}
	.flag {
		overflow: hidden;
		flex: none;
		width: 52px;
		height: 52px;
		border-radius: 12px;
		display: grid;
		place-items: center;
		background: var(--mint);
		color: var(--mintink);
		font: 700 18px 'Space Grotesk', sans-serif;
	}
	.stepper {
		list-style: none;
		padding: 0;
		margin: 20px 0;
		display: grid;
		grid-template-columns: repeat(4, minmax(0, 1fr));
		gap: 8px;
		counter-reset: none;
	}
	.stepper li {
		display: flex;
		gap: 10px;
		align-items: center;
		padding: 12px 14px;
		margin: 0;
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 10px;
		color: var(--ink2);
		font-weight: 600;
		font-size: 14px;
	}
	.stepper li.done {
		color: var(--ink);
	}
	.stepper li.now {
		border-color: var(--acc);
		color: var(--ink);
	}
	.stepper .n {
		width: 26px;
		height: 26px;
		border-radius: 50%;
		display: grid;
		place-items: center;
		flex: none;
		background: var(--panel2);
		font-size: 13px;
	}
	.stepper .done .n {
		background: var(--acc);
		color: #ffffff;
	}
	.grid {
		display: grid;
		grid-template-columns: minmax(0, 1.15fr) minmax(0, 1fr);
		gap: 16px;
		align-items: start;
	}
	.stack {
		display: grid;
		gap: 16px;
	}
	.panel {
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
		padding: 16px 18px;
	}
	.ph {
		display: flex;
		justify-content: space-between;
		align-items: center;
		gap: 12px;
		margin-bottom: 8px;
	}
	.ph h2 {
		margin: 0;
	}
	.row {
		display: flex;
		gap: 10px;
		flex-wrap: wrap;
		margin-top: 14px;
	}
	.row form {
		margin: 0;
	}
	code {
		font-size: 13px;
		word-break: break-all;
	}
	.checks {
		list-style: none;
		padding: 0;
		margin: 14px 0 0;
		display: grid;
		gap: 6px;
	}
	.checks li {
		display: grid;
		grid-template-columns: 24px 150px minmax(0, 1fr);
		gap: 8px;
		align-items: baseline;
		margin: 0;
		padding: 8px 10px;
		border-radius: 8px;
		background: var(--panel2);
		font-size: 14px;
	}
	.checks .mark {
		color: var(--up);
		font-weight: 700;
	}
	.checks li.bad .mark {
		color: var(--down);
	}
	.block {
		border-left: 3px solid var(--warn);
		padding-left: 12px;
	}
	.revoked {
		opacity: 0.55;
	}
	td .btn {
		min-height: 30px !important;
		padding: 0 10px;
	}
	@media (max-width: 960px) {
		.grid {
			grid-template-columns: minmax(0, 1fr);
		}
		.stepper {
			grid-template-columns: repeat(2, minmax(0, 1fr));
		}
		.checks li {
			grid-template-columns: 24px minmax(0, 1fr);
		}
		.checks li .note {
			grid-column: 2;
		}
	}
</style>
