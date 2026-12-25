<script lang="ts">
	import { enhance } from '$app/forms';
	import { page } from '$app/state';
	import { ADMIN_LEVELS, hasLevel, LEVEL_INFO } from '$lib/adminLevel';
	import { dateTime } from '$lib/format';

	let { data, form } = $props();
	const director = $derived(hasLevel(page.data.user?.admin_level, 'director'));
	const f = $derived(form as { ok?: string; error?: string } | null);
	let busy = $state(false);
	const submit = () => {
		busy = true;
		return async ({ update }: { update: () => Promise<void> }) => {
			await update();
			busy = false;
		};
	};
	const confirmRemove = ({ formData, cancel }: { formData: FormData; cancel: () => void }) => {
		if (!confirm(`Take ${formData.get('email')} off the JEX team?`)) return cancel();
		return submit();
	};
</script>

<svelte:head><title>Team · Exchange admin · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Team</h1>
		<p class="lede">Who works on JEX, and how much each person can do. Only directors change this list, and nobody can change their own level.</p>
		{#if f?.error}<p class="error" role="alert">{f.error}</p>{/if}
		{#if f?.ok}<p class="ok" role="status">{f.ok}</p>{/if}

		<div class="scroll tbl">
			<table>
				<thead><tr><th>Person</th><th>Level</th><th>Since</th><th></th></tr></thead>
				<tbody>
					{#each data.team as m (m.id + m.level)}
						<tr>
							<td>{m.email}{#if m.you}{' '}<span class="pill">You</span>{/if}</td>
							<td>
								{#if director && !m.you}
									<form method="POST" action="?/set" class="set" use:enhance={submit}>
										<input type="hidden" name="email" value={m.email} />
										<select name="level" aria-label="Level of {m.email}">
											{#each ADMIN_LEVELS as l}<option value={l} selected={l === m.level}>{LEVEL_INFO[l].label}</option>{/each}
										</select>
										<button class="btn ghost" disabled={busy}>Save</button>
									</form>
								{:else}{LEVEL_INFO[m.level].label}{/if}
							</td>
							<td class="note">{dateTime(m.added_at)}</td>
							<td>
								{#if director && !m.you}
									<form method="POST" action="?/remove" use:enhance={confirmRemove}>
										<input type="hidden" name="email" value={m.email} />
										<button class="btn ghost" disabled={busy}>Remove</button>
									</form>
								{/if}
							</td>
						</tr>
					{/each}
				</tbody>
			</table>
		</div>

		<div class="tools" style="margin-top:24px">
			<div class="card">
				<h2>Levels</h2>
				<p class="note">Each level can do everything the one before it can.</p>
				<dl class="lv">
					{#each ADMIN_LEVELS as l}<dt>{LEVEL_INFO[l].label}</dt><dd>{LEVEL_INFO[l].can}</dd>{/each}
				</dl>
			</div>
			{#if director}
				<div class="card">
					<h2>Add someone</h2>
					<p class="note">They need a JEX login first.</p>
					<form class="form" method="POST" action="?/set" use:enhance={submit}>
						<div class="row">
							<label>Email <input name="email" type="email" required /></label>
							<label>
								Level
								<select name="level">{#each ADMIN_LEVELS as l}<option value={l}>{LEVEL_INFO[l].label}</option>{/each}</select>
							</label>
						</div>
						<div class="row"><button class="btn" disabled={busy}>Add to the team</button></div>
					</form>
				</div>
			{/if}
		</div>
		<p class="note">Developers who only need the status page are added there as <a href="/status#team">maintainers</a>.</p>
	</div>
</section>

<style>
	.set {
		display: flex;
		gap: 8px;
		align-items: center;
	}
	.set select {
		width: auto;
		min-height: 32px;
		padding: 2px 8px;
	}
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
