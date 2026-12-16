<script lang="ts">
	import { STATUS_LABEL, day } from '$lib/site/applications';
	let { data } = $props();
	const filters = [['', 'All'], ['submitted', 'New'], ['reviewing', 'Reviewing'], ['approved', 'Approved'], ['declined', 'Declined'], ['withdrawn', 'Withdrawn']];
</script>

<svelte:head><title>Applications · JEX admin</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Membership applications</h1>
		<p class="lede">Countries asking to join JEX. Approving one lets you add it on Countries.</p>
		<p class="row" style="display:flex;gap:8px;flex-wrap:wrap">
			{#each filters as [k, label]}
				<a class="btn" class:ghost={data.status !== k} href={k ? `?status=${k}` : '?'}>{label}</a>
			{/each}
		</p>
		{#if data.applications.length === 0}
			<div class="empty"><b>Nothing here</b>No applications with this status.</div>
		{:else}
			<div class="scroll tbl">
				<table>
					<thead><tr><th>Country</th><th>Contact</th><th>Currency</th><th>Sent</th><th>Status</th></tr></thead>
					<tbody>
						{#each data.applications as a}
							<tr>
								<td><a href="/admin/applications/{a.id}"><b>{a.country_name}</b></a></td>
								<td>{a.contact_name}<br /><span class="note">{a.contact_role}</span></td>
								<td>{a.currency_code}</td>
								<td>{day(a.created_at)}</td>
								<td><span class="pill" class:good={a.status === 'approved'} class:warn={a.status === 'declined'}>{STATUS_LABEL[a.status]}</span></td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		{/if}
	</div>
</section>
