<script lang="ts">
	import { bankTheme } from '$lib/bank/theme';
	import { when } from '$lib/bank/money';
	let { data } = $props();
	const t = $derived(bankTheme(data.site));
	const detail = (d: Record<string, unknown> | null) => (d ? Object.entries(d).map(([k, v]) => `${k}: ${v}`).join(', ') : '');
</script>

<svelte:head><title>Audit log · Console</title></svelte:head>

<h1>Audit log</h1>
<p class="muted">Every central bank action, with who did it and why. Entries can never be changed or deleted.</p>
<div class="scroll">
	<table>
		<thead><tr><th>When</th><th>Who</th><th>Action</th><th>Reason</th><th>Details</th></tr></thead>
		<tbody>
			{#each data.actions as a}
				<tr>
					<td>{when(a.created_at, t.theme.locale)}</td>
					<td>{a.staff ?? 'JEX'}</td>
					<td>{a.action.replace(/_/g, ' ')}{#if a.target && a.target.startsWith('TX-')}<br /><span class="mono muted">{a.target}</span>{/if}</td>
					<td>{a.reason ?? ''}</td>
					<td class="muted">{detail(a.details)}</td>
				</tr>
			{/each}
		</tbody>
	</table>
</div>
{#if data.actions.length === 200}<p><a href="?before={data.actions[199].id}">Older →</a></p>{/if}
