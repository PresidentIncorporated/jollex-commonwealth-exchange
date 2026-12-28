<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { day } from '$lib/bank/money';
	import FormModal from '$lib/components/FormModal.svelte';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	type Member = (typeof data.staff)[number];
	let adding = $state(false);
	let role = $state<Member | null>(null);
	let remove = $state<Member | null>(null);
	const gov = $derived(data.overview.role === 'governor');
</script>

<svelte:head><title>Staff · Console</title></svelte:head>

<div class="spread">
	<h1>Staff</h1>
	{#if gov}<button type="button" class="btn" onclick={() => (adding = true)}>Add staff</button>{/if}
</div>
<ul class="muted">
	<li><b>Governor:</b> everything, including creating money, branding and staff.</li>
	<li><b>Officer:</b> approves customers, opens, freezes and closes accounts, moves and reverses money.</li>
	<li><b>Viewer:</b> can look, can't change anything.</li>
</ul>
<div class="scroll">
	<table>
		<thead><tr><th>Email</th><th>Role</th><th>Since</th>{#if gov}<th></th>{/if}</tr></thead>
		<tbody>
			{#each data.staff as s}
				<tr><td>{s.email}{#if s.you}{' '}<span class="chip">you</span>{/if}</td><td style="text-transform:capitalize">{s.role}</td><td>{day(s.added_at, t.theme.locale)}</td>
					{#if gov}<td><div class="row" style="justify-content:flex-end">
						<button type="button" class="btn small ghost" onclick={() => (role = s)}>Change role</button>
						<button type="button" class="btn small ghost" onclick={() => (remove = s)}>Remove</button>
					</div></td>{/if}
				</tr>
			{/each}
		</tbody>
	</table>
</div>

{#snippet roles(now: string)}
	<label>
		Role
		<select name="role">
			{#each ['officer', 'viewer', 'governor'] as r}<option value={r} selected={r === now}>{r[0].toUpperCase() + r.slice(1)}</option>{/each}
		</select>
	</label>
{/snippet}

<FormModal bind:open={adding} title="Add staff" action="?/staff" submit="Add" busyLabel="Adding…">
	<label>Their login email <input name="email" type="email" required /><span class="hint">They first create a login on this bank's sign-up page. Staff logins work only for this bank.</span></label>
	{@render roles('officer')}
</FormModal>

<FormModal open={!!role} onclose={() => (role = null)} title="Change role" action="?/staff" submit="Save role">
	<p>{role?.email}</p>
	<input type="hidden" name="email" value={role?.email} />
	{@render roles(role?.role ?? 'officer')}
</FormModal>

<FormModal open={!!remove} onclose={() => (remove = null)} title="Remove from staff?" action="?/staff" submit="Remove" danger>
	<p>{remove?.email} loses access to this console.</p>
	<input type="hidden" name="email" value={remove?.email} />
	<input type="hidden" name="role" value="remove" />
</FormModal>
