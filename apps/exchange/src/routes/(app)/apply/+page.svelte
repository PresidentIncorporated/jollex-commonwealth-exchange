<script lang="ts">
	let { data, form } = $props();
	const v = $derived((form?.values ?? {}) as Record<string, string>);
</script>

<svelte:head><title>Apply to join · JEX</title></svelte:head>

<section class="band">
	<div class="wrap narrow" style="max-width:720px">
		<h1>Apply to join JEX</h1>
		{#if data.open}
			<p class="ok">You already have an application for <b>{data.open.country}</b> waiting for review. <a href="/account">See its status</a>.</p>
		{:else}
			<p class="lede">Tell us about your country. The Membership Committee reads every application. We'll reply to <b>{data.email}</b>.</p>
			{#if form?.error}<p class="error" role="alert">{form.error}</p>{/if}
			<form method="POST" class="form">
				<div style="position:absolute;left:-9999px" aria-hidden="true"><label for="company">Leave this empty</label><input id="company" name="company" tabindex="-1" autocomplete="off" /></div>

				<h2 style="margin-top:12px">About you</h2>
				<label for="contact_name">Your name</label>
				<input id="contact_name" name="contact_name" required maxlength="120" value={v.contact_name ?? ''} />
				<label for="contact_role">Your role in your government</label>
				<p class="hint">For example: Governor of the central bank, Minister of Finance.</p>
				<input id="contact_role" name="contact_role" required maxlength="120" value={v.contact_role ?? ''} />

				<h2 style="margin-top:24px">Your country</h2>
				<label for="country_name">Country name</label>
				<input id="country_name" name="country_name" required maxlength="120" value={v.country_name ?? ''} />
				<label for="website">Official website</label>
				<input id="website" name="website" type="url" required placeholder="https://" maxlength="300" value={v.website ?? ''} />
				<label for="founded">When was it founded?</label>
				<p class="hint">Countries need at least 3 to 6 months of history.</p>
				<input id="founded" name="founded" required maxlength="60" placeholder="e.g. March 2024" value={v.founded ?? ''} />
				<label for="citizens">About how many citizens?</label>
				<input id="citizens" name="citizens" type="number" min="1" required value={v.citizens ?? ''} />
				<label for="government">How is your country governed?</label>
				<p class="hint">Who makes laws, who runs the central bank, and how decisions are made. 20 to 2000 characters.</p>
				<textarea id="government" name="government" required minlength="20" maxlength="2000">{v.government ?? ''}</textarea>

				<h2 style="margin-top:24px">Money and banking</h2>
				<label for="currency_name">Currency name</label>
				<input id="currency_name" name="currency_name" required maxlength="60" value={v.currency_name ?? ''} />
				<label for="currency_code">Currency code</label>
				<p class="hint">3 letters, like AUR.</p>
				<input id="currency_code" name="currency_code" required pattern={'[A-Za-z]{3}'} maxlength="3" style="max-width:140px;text-transform:uppercase" value={v.currency_code ?? ''} />
				<label for="bank_mode">How would your bank connect?</label>
				<select id="bank_mode" name="bank_mode" required>
					<option value="hosted" selected={v.bank_mode === 'hosted'}>Hosted: use JEX's banking software</option>
					<option value="connected" selected={v.bank_mode === 'connected'}>Connected: plug in our own bank</option>
					<option value="undecided" selected={v.bank_mode === 'undecided'}>Not sure yet</option>
				</select>

				<h2 style="margin-top:24px">Anything else</h2>
				<label for="vouching_member">Which member country vouches for you? (optional)</label>
				<input id="vouching_member" name="vouching_member" maxlength="120" value={v.vouching_member ?? ''} />
				<label for="rule_changes">Rules you would change (optional)</label>
				<textarea id="rule_changes" name="rule_changes" maxlength="2000">{v.rule_changes ?? ''}</textarea>
				<label for="notes">Anything else we should know (optional)</label>
				<textarea id="notes" name="notes" maxlength="2000">{v.notes ?? ''}</textarea>

				<div class="row"><button class="btn">Send application</button><a class="btn ghost" href="/join">What joining involves</a></div>
			</form>
		{/if}
	</div>
</section>
