<script lang="ts">
	import { page } from '$app/state';
	import { hasLevel, type AdminLevel } from '$lib/adminLevel';
	import { STATUS_LABEL, BANK_MODE_LABEL, day } from '$lib/site/applications';
	let { data, form } = $props();
	const can = (need: AdminLevel) => hasLevel(page.data.user?.admin_level, need);
	const a = $derived(data.a);
	const closed = $derived(['approved', 'declined', 'withdrawn'].includes(a.status));
</script>

<svelte:head><title>{a.country_name} · Applications · JEX admin</title></svelte:head>

<section class="band">
	<div class="wrap g2">
		<div>
			<p><a href="/admin/applications">← All applications</a></p>
			<h1>{a.country_name}</h1>
			<p><span class="pill" class:good={a.status === 'approved'} class:warn={a.status === 'declined'}>{STATUS_LABEL[a.status]}</span></p>
			<dl class="facts">
				<dt>Contact</dt><dd>{a.contact_name}, {a.contact_role}</dd>
				<dt>Email</dt><dd><a href="mailto:{a.contact_email}">{a.contact_email}</a></dd>
				<dt>Website</dt><dd><a href={a.website} rel="noopener noreferrer nofollow" target="_blank">{a.website}</a></dd>
				<dt>Founded</dt><dd>{a.founded}</dd>
				<dt>Citizens</dt><dd>{a.citizens.toLocaleString('en-GB')}</dd>
				<dt>Government</dt><dd>{a.government}</dd>
				<dt>Currency</dt><dd>{a.currency_name} ({a.currency_code})</dd>
				<dt>Bank</dt><dd>{BANK_MODE_LABEL[a.bank_mode]}</dd>
				<dt>Vouched for by</dt><dd>{a.vouching_member ?? 'Nobody named'}</dd>
				<dt>Rule changes</dt><dd>{a.rule_changes ?? 'None'}</dd>
				<dt>Other notes</dt><dd>{a.notes ?? 'None'}</dd>
				<dt>Sent</dt><dd>{day(a.created_at)}</dd>
			</dl>
		</div>
		<div>
			<div class="card">
				<h2>Review</h2>
				{#if form?.error}<p class="error" role="alert">{form.error}</p>{/if}
				{#if form?.message}<p class="ok" role="status">{form.message}</p>{/if}
				{#if closed}
					<p>This application is closed{a.reviewed_at ? ` (${day(a.reviewed_at)}${a.reviewed_by_email ? `, by ${a.reviewed_by_email}` : ''})` : ''}.</p>
					{#if a.review_note}<p><b>Note:</b> {a.review_note}</p>{/if}
				{:else}
					<form method="POST" class="form">
						<label for="note">Note to the applicant</label>
						<p class="hint">They see this on their account page. Required when declining.</p>
						<textarea id="note" name="note" maxlength="2000">{a.review_note ?? ''}</textarea>
						<div class="row">
							{#if a.status === 'submitted'}<button class="btn ghost" disabled={!can('reviewer')} name="status" value="reviewing">Mark as being reviewed</button>{/if}
							<button class="btn" disabled={!can('reviewer')} name="status" value="approved">Approve</button>
							<button class="btn ghost" disabled={!can('reviewer')} name="status" value="declined">Decline</button>
						</div>
					</form>
					<p class="note">After approving, add the country on <a href="/admin/countries">Countries</a>: the form can fill itself in from this application.</p>
				{/if}
			</div>
		</div>
	</div>
</section>
