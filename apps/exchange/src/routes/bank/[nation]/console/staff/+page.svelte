<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { day } from '$lib/bank/money';
	import Flash from '$lib/bank/Flash.svelte';
	let { data, form } = $props();
	const t = $derived(bankTheme(data.site));
	const gov = $derived(data.overview.role === 'governor');
</script>

<svelte:head><title>Staff · Console</title></svelte:head>

<h1>Staff</h1>
<Flash {form} />
<ul class="muted">
	<li><b>Governor:</b> everything, including creating money, branding and staff.</li>
	<li><b>Officer:</b> approves customers, opens, freezes and closes accounts, moves and reverses money.</li>
	<li><b>Viewer:</b> can look, can't change anything.</li>
</ul>
<div class="scroll">
	<table>
		<thead><tr><th>Email</th><th>Role</th><th>Since</th></tr></thead>
		<tbody>
			{#each data.staff as s}
				<tr><td>{s.email}{#if s.you}{' '}<span class="chip">you</span>{/if}</td><td style="text-transform:capitalize">{s.role}</td><td>{day(s.added_at, t.theme.locale)}</td></tr>
			{/each}
		</tbody>
	</table>
</div>
{#if gov}
	<form method="POST" action="?/staff" class="panel plain" style="max-width:560px;margin-top:var(--gap)">
		<h2>Add, change or remove</h2>
		<p class="muted">The person first creates a login on this bank's sign-up page. Staff logins work only for this bank.</p>
		<label for="email">Their login email</label>
		<input id="email" name="email" type="email" required />
		<label for="role">Role</label>
		<select id="role" name="role">
			<option value="officer">Officer</option>
			<option value="viewer">Viewer</option>
			<option value="governor">Governor</option>
			<option value="remove">Remove from staff</option>
		</select>
		<p style="margin-top:12px"><button class="btn">Save</button></p>
	</form>
{/if}
