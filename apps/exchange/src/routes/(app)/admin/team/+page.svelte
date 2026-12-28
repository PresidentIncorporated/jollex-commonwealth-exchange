<script lang="ts">
	import FormModal from '$lib/components/FormModal.svelte';
	import { page } from '$app/state';
	import { ADMIN_LEVELS, hasLevel, LEVEL_INFO } from '$lib/adminLevel';
	import { dateTime } from '$lib/format';

	let { data } = $props();
	const director = $derived(hasLevel(page.data.user?.admin_level, 'director'));
	type Member = (typeof data.team)[number];
	let adding = $state(false);
	let level = $state<Member | null>(null);
	let remove = $state<Member | null>(null);
</script>

<svelte:head><title>Team · Exchange admin · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<div class="top">
			<h1>Team</h1>
			{#if director}<button class="btn" type="button" onclick={() => (adding = true)}>Add someone</button>{/if}
		</div>
		<p class="lede">Who works on JEX, and how much each person can do. Only directors change this list, and nobody can change their own level.</p>

		<div class="scroll tbl">
			<table>
				<thead><tr><th>Person</th><th>Level</th><th>Since</th><th></th></tr></thead>
				<tbody>
					{#each data.team as m (m.id + m.level)}
						<tr>
							<td>{m.email}{#if m.you}{' '}<span class="pill">You</span>{/if}</td>
							<td>{LEVEL_INFO[m.level].label}</td>
							<td class="note">{dateTime(m.added_at)}</td>
							<td>
								{#if director && !m.you}
									<div class="acts end">
										<button type="button" class="btn ghost sm" onclick={() => (level = m)}>Change level</button>
										<button type="button" class="btn ghost sm" onclick={() => (remove = m)}>Remove</button>
									</div>
								{/if}
							</td>
						</tr>
					{/each}
				</tbody>
			</table>
		</div>

		<h2 class="sec">Levels</h2>
		<p class="note">Each level can do everything the one before it can.</p>
		<dl class="lv">
			{#each ADMIN_LEVELS as l}<dt>{LEVEL_INFO[l].label}</dt><dd>{LEVEL_INFO[l].can}</dd>{/each}
		</dl>
		<p class="note">Developers who only need the status page are added there as <a href="/status#team">maintainers</a>.</p>
	</div>
</section>

{#snippet levels(now?: string)}
	<label>
		Level
		<select name="level">{#each ADMIN_LEVELS as l}<option value={l} selected={l === now}>{LEVEL_INFO[l].label}: {LEVEL_INFO[l].can}</option>{/each}</select>
	</label>
{/snippet}

<FormModal bind:open={adding} title="Add someone to the team" action="?/set" submit="Add to the team">
	<label>Email <input name="email" type="email" required /><span class="hint">They need a JEX login first.</span></label>
	{@render levels()}
</FormModal>

<FormModal open={!!level} onclose={() => (level = null)} title="Change level" action="?/set" submit="Save level">
	<p>{level?.email}</p>
	<input type="hidden" name="email" value={level?.email} />
	{@render levels(level?.level)}
</FormModal>

<FormModal open={!!remove} onclose={() => (remove = null)} title="Remove from the team?" action="?/remove" submit="Remove" danger>
	<p>{remove?.email} will no longer be able to open Exchange admin.</p>
	<input type="hidden" name="email" value={remove?.email} />
</FormModal>

<style>
	.lv {
		display: grid;
		grid-template-columns: auto minmax(0, 1fr);
		gap: 8px 16px;
		margin: 12px 0 0;
	}
	.lv dt {
		font-weight: 600;
	}
	.lv dd {
		margin: 0;
	}
</style>
