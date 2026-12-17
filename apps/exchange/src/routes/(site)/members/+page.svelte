<script lang="ts">
	import { date, tierLabel } from '$lib/format';
	import { bankLinkAttrs } from '$lib/bankSite';
	import Reputation from '$lib/proposal/Reputation.svelte';
	import Reputation2 from '$lib/proposal/Reputation2.svelte';
	let { data } = $props();
	const members = $derived(data.snapshot?.members ?? []);
	const incidents = $derived(data.snapshot?.incidents ?? []);
</script>

<svelte:head><title>Members · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Members</h1>
		<p class="lede">Every member country, its report card level, and every problem on its public record. Nothing on the record is ever erased.</p>
		{#if data.dbError}<p class="error">{data.dbError}</p>{/if}

		{#if members.length === 0 && !data.dbError}
			<div class="empty"><b>No members yet</b>Founding members are being invited now. <a href="/join">See how to join</a>.</div>
		{:else if members.length}
			<div class="scroll">
				<table>
					<thead><tr><th>Country</th><th>Currency</th><th>Level</th><th>How it connects</th><th>Joined</th><th class="n">Problems on record</th></tr></thead>
					<tbody>
						{#each members as m}
							<tr>
								<td><b>{m.name}</b> <span class="note">{m.code}</span></td>
								<td>{m.currency_code ?? '–'}</td>
								<td>
									<span class="pill" class:warn={m.tier === 'suspended' || m.tier === 'probation'}>{tierLabel(m.tier)}</span>
									{#if m.suspension_reason}<br /><span class="note">{m.suspension_reason}</span>{/if}
								</td>
								<td>
									{m.membership === 'hosted' ? 'Hosted (uses JEX software)' : 'Connected (its own system)'}
									{#if data.bankSites[m.code]}
										<br /><a href={data.bankSites[m.code]} {...bankLinkAttrs(data.bankSites[m.code])}>Visit its central bank{data.bankSites[m.code].startsWith('/') ? ' →' : ' ↗'}</a>
									{/if}
								</td>
								<td>{date(m.joined_at)}</td>
								<td class="n">{m.incidents}{#if m.serious_incidents} <span class="note">({m.serious_incidents} serious)</span>{/if}</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		{/if}
	</div>
</section>

<section class="band alt">
	<div class="wrap">
		<h2>Public record</h2>
		{#if incidents.length === 0}
			<div class="empty"><b>Nothing on the record</b>Flags, brakes, suspensions and decided complaints will appear here, with each country's side of the story.</div>
		{:else}
			<div class="scroll">
				<table>
					<thead><tr><th>Number</th><th>Date</th><th>Country</th><th>What happened</th><th>Decision</th></tr></thead>
					<tbody>
						{#each incidents as i}
							<tr>
								<td><b>{i.id}</b>{#if i.supersedes}<br /><span class="note">updates {i.supersedes}</span>{/if}</td>
								<td>{date(i.created_at)}</td>
								<td>{i.nation_name}</td>
								<td>
									<span class="pill" class:warn={i.severity !== 'info'}>{i.severity}</span> {i.summary}
									{#if i.nation_response}<br /><span class="note">Their side: {i.nation_response}</span>{/if}
								</td>
								<td>{i.decision ?? 'Pending'}</td>
							</tr>
						{/each}
					</tbody>
				</table>
			</div>
		{/if}
	</div>
</section>

<Reputation />
<Reputation2 />
