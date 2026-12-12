<script lang="ts">
	import { page } from '$app/state';
	import { STATUS_LABEL, BANK_MODE_LABEL, day } from '$lib/site/applications';
	let { data, form } = $props();
	const open = $derived(data.me.applications.find((a) => a.status === 'submitted' || a.status === 'reviewing'));
</script>

<svelte:head><title>Your account · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Your account</h1>
		<p class="lede">Signed in as <b>{data.me.email}</b>.</p>
		{#if form?.error}<p class="error" role="alert">{form.error}</p>{/if}
		{#if page.url.searchParams.has('sent') && !form}<p class="ok" role="status">Application sent. The Membership Committee will review it, and you'll see its status here.</p>{/if}
		{#if form?.message}<p class="ok" role="status">{form.message}</p>{/if}

		<h2>Membership applications</h2>
		{#if data.me.applications.length === 0}
			<div class="empty"><b>No applications yet</b>Want your country to join? <a href="/apply">Apply to join JEX</a>.</div>
		{:else}
			{#if !open}<p><a class="btn" href="/apply">Start a new application</a></p>{/if}
			<div class="g2">
				{#each data.me.applications as a}
					<div class="card">
						<h3>{a.country_name}</h3>
						<p><span class="pill" class:good={a.status === 'approved'} class:warn={a.status === 'declined'}>{STATUS_LABEL[a.status]}</span></p>
						<dl class="facts">
							<dt>Sent</dt><dd>{day(a.created_at)}</dd>
							<dt>Currency</dt><dd>{a.currency_name} ({a.currency_code})</dd>
							<dt>Bank</dt><dd>{BANK_MODE_LABEL[a.bank_mode]}</dd>
							{#if a.review_note}<dt>Note from JEX</dt><dd>{a.review_note}</dd>{/if}
						</dl>
						{#if a.status === 'submitted' || a.status === 'reviewing'}
							<form method="POST" action="?/withdraw" style="margin-top:14px">
								<input type="hidden" name="id" value={a.id} />
								<button class="btn ghost">Withdraw application</button>
							</form>
						{/if}
					</div>
				{/each}
			</div>
		{/if}
	</div>
</section>
