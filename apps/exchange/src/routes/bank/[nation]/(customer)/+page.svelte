<script lang="ts">
	import { enhance } from '$app/forms';
	import { accountName } from '$lib/bank/accounts';
	import { bankTheme } from '$lib/bank/theme';
	import { money, when } from '$lib/bank/money';
	import PublicHome from '$lib/bank/PublicHome.svelte';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const c = $derived(data.me?.customer ?? null);
	const dec = $derived(data.site.currency!.decimals);
	const country = $derived(data.site.nation.name.replace(/\s*\(.*\)$/, ''));
	const total = $derived(data.me ? data.me.accounts.reduce((s, a) => s + BigInt(a.balance), 0n) : 0n);
	// Arrange: the customer puts their accounts in their own order (saved at the bank).
	let arranging = $state(false);
	let order = $state<string[]>([]);
	let dragging = $state<string | null>(null);
	const byId = $derived(new Map((data.me?.accounts ?? []).map((a) => [a.id, a])));
	function startArranging() {
		order = data.me!.accounts.map((a) => a.id);
		arranging = true;
	}
	function move(i: number, by: number) {
		const j = i + by;
		if (j < 0 || j >= order.length) return;
		const next = [...order];
		[next[i], next[j]] = [next[j], next[i]];
		order = next;
	}
	function dropOn(target: string) {
		if (!dragging || dragging === target) return;
		const next = order.filter((id) => id !== dragging);
		next.splice(next.indexOf(target), 0, dragging);
		order = next;
	}
</script>

{#if !data.user}
	<PublicHome site={data.site} base={data.base} />
{:else if !c || c.status === 'rejected'}
	<h1>Step 2 of 2: your details</h1>
	<p>{country}'s central bank checks these before opening your account. Use your name as it appears on your {country} ID.</p>
	{#if c?.status === 'rejected'}
		<p class="alert">Your last application was declined{c.status_note ? `: ${c.status_note}` : '.'} You can apply again.</p>
	{/if}
	{#if form?.error}<p class="alert" role="alert">{form.error}</p>{/if}
	<form method="POST" action="?/apply" class="panel" style="max-width:520px">
		<label for="full_name">Full name</label>
		<input id="full_name" name="full_name" required minlength="2" maxlength="120" autocomplete="name" value={c?.full_name ?? ''} />
		<label for="national_id">{country} ID or citizen number (if you have one)</label>
		<input id="national_id" name="national_id" maxlength="60" value={c?.national_id ?? ''} />
		<p class="muted">Other customers only ever see your first name and last initial.</p>
		<button class="btn">Send application</button>
	</form>
{:else if c.status === 'pending'}
	<h1>Application received</h1>
	<div class="panel">
		<p>Thanks, {c.full_name.split(' ')[0]}. {country}'s central bank is checking your details. Your checking account opens as soon as they approve it.</p>
		<p class="muted">Sent {when(c.created_at)}.</p>
	</div>
{:else if c.status === 'closed'}
	<h1>Your relationship with this bank has ended</h1>
	<p>Contact {country}'s central bank if you think this is a mistake.</p>
{:else}
	<div class="spread">
		<h1>Hello, {c.full_name.split(' ')[0]}</h1>
		<a class="btn" href="{data.base}/send">Send money</a>
	</div>
	{#if c.status === 'frozen'}
		<p class="alert">Your customer record is frozen{c.status_note ? `: ${c.status_note}` : '.'} You can't send money until the central bank lifts it.</p>
	{/if}
	{#if form?.error}<p class="alert" role="alert">{form.error}</p>{/if}
	{#if arranging}
		<form
			method="POST"
			action="?/order"
			class="panel arrange"
			use:enhance={() => async ({ result, update }) => {
				await update();
				if (result.type === 'success') arranging = false;
			}}
		>
			<p class="muted">Drag your accounts, or use the arrows, to put them in the order you want. The menu follows the same order.</p>
			<ol>
				{#each order as id, i (id)}
					{@const a = byId.get(id)}
					{#if a}
						<li
							draggable="true"
							class:dragging={dragging === id}
							ondragstart={() => (dragging = id)}
							ondragend={() => (dragging = null)}
							ondragover={(e) => { e.preventDefault(); dropOn(id); }}
							ondrop={(e) => e.preventDefault()}
						>
							<span class="handle" aria-hidden="true">⋮⋮</span>
							<span class="what">{accountName(t.theme, a, data.me!.accounts)} <small class="muted mono">{a.number}</small></span>
							<b>{money(t.theme, a.balance, dec)}</b>
							<button type="button" class="btn ghost small" onclick={() => move(i, -1)} disabled={i === 0} aria-label="Move {accountName(t.theme, a, data.me!.accounts)} up">↑</button>
							<button type="button" class="btn ghost small" onclick={() => move(i, 1)} disabled={i === order.length - 1} aria-label="Move {accountName(t.theme, a, data.me!.accounts)} down">↓</button>
							<input type="hidden" name="id" value={id} />
						</li>
					{/if}
				{/each}
			</ol>
			<div class="row">
				<button class="btn">Save order</button>
				<button type="button" class="btn ghost" onclick={() => (arranging = false)}>Cancel</button>
			</div>
		</form>
	{:else}
	{#if data.me!.accounts.length > 1}
		<div class="arrange-bar"><button type="button" class="btn ghost small" onclick={startArranging}>Arrange accounts</button></div>
	{/if}
	<div class="grid">
		{#each data.me!.accounts as a}
			<a class="tile" href="{data.base}/accounts/{a.id}">
				<span>{accountName(t.theme, a, data.me!.accounts)} {#if a.status !== 'open'}<span class="chip warn">{a.status}</span>{/if}</span>
				<b>{money(t.theme, a.balance, dec)}</b>
				<small class="mono">{a.number}</small>
			</a>
		{/each}
		{#if data.me!.accounts.length > 1}
			<div class="tile"><span>Total</span><b>{money(t.theme, total, dec)}</b></div>
		{/if}
	</div>
	{/if}
	<h2>Recent activity</h2>
	{#if data.me!.recent.length === 0}
		<p class="muted">No payments yet. Your account number is <span class="mono">{data.me!.accounts[0]?.number}</span>: share it to get paid.</p>
	{:else}
		<div class="scroll">
			<table>
				<thead><tr><th>Date</th><th>Who</th><th>Note</th><th class="n">Amount</th></tr></thead>
				<tbody>
					{#each data.me!.recent as h}
						<tr>
							<td>{when(h.created_at, t.theme.locale)}</td>
							<td>{h.other_name}<br /><span class="muted mono">{h.other_number}</span></td>
							<td>{h.note ?? ''}{#if h.reversed}{' '}<span class="chip warn">reversed</span>{/if}{#if h.kind === 'reversal'}{' '}<span class="chip">reversal</span>{/if}</td>
							<td class="n" class:in={h.direction === 'in'}>{h.direction === 'in' ? '+' : '−'}{money(t.theme, h.amount, dec)}</td>
						</tr>
					{/each}
				</tbody>
			</table>
		</div>
	{/if}
{/if}

<style>
	.arrange-bar { display: flex; justify-content: flex-end; margin-bottom: 8px; }
	.arrange ol { list-style: none; margin: 0 0 12px; padding: 0; display: grid; gap: 6px; }
	.arrange li {
		display: flex; align-items: center; gap: 10px; padding: 10px 12px;
		border: 1px solid var(--line); border-radius: var(--n-radius); background: var(--n-surface); cursor: grab;
	}
	.arrange li.dragging { opacity: 0.5; }
	.arrange .handle { color: var(--muted); letter-spacing: -2px; user-select: none; }
	.arrange .what { flex: 1; min-width: 0; }
	.arrange .what small { display: block; }
</style>
