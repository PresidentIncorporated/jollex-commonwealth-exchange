<script lang="ts">
	import { untrack } from 'svelte';
	import { enhance } from '$app/forms';
	import Flash from '$lib/bank/Flash.svelte';
	import { when } from '$lib/bank/money';
	import { bankTheme } from '$lib/bank/theme';
	import { RESERVED_SLUGS, SITE_LIMITS as L, siteContent, slugify } from '$lib/bank/site';
	import type { SiteContent } from '$lib/bank/types';

	let { data, form: rawForm } = $props();
	const form = $derived(rawForm as { message?: string; error?: string } | null);
	const t = $derived(bankTheme(data.site));
	const gov = $derived(data.overview.role === 'governor');
	const home = $derived(data.home);

	// What's being edited. Starts from the published website.
	// Editing starts from the published website (only once: later changes come from the editor).
	const start = untrack(() => siteContent(data.site));
	let c = $state<SiteContent>(structuredClone(start));
	let saved = $state(JSON.stringify(start));
	const dirty = $derived(JSON.stringify(c) !== saved);
	let busy = $state(false);
	// Pages whose address was typed by hand keep it; the others follow their title.
	let manual = $state<boolean[]>(start.pages.map(() => true));

	const slugProblem = (slug: string, i: number) => {
		if (!slug) return 'Needs an address.';
		if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(slug)) return 'Use only lowercase letters, numbers and dashes.';
		if (RESERVED_SLUGS.includes(slug)) return 'The bank uses this address itself.';
		if (c.pages.findIndex((p) => p.slug === slug) !== i) return 'Another page has this address.';
		return null;
	};
	const problems = $derived(c.pages.some((p, i) => slugProblem(p.slug, i)) || c.sections.some((s) => !s.title.trim()) || c.pages.some((p) => !p.title.trim()));

	const move = <T,>(list: T[], i: number, d: -1 | 1) => {
		const j = i + d;
		if (j < 0 || j >= list.length) return;
		[list[i], list[j]] = [list[j], list[i]];
	};
	const addSection = () => c.sections.push({ title: '', body: '' });
	const addPage = () => {
		c.pages.push({ slug: '', title: '', body: '', in_menu: true });
		manual.push(false);
	};
	const removePage = (i: number) => {
		c.pages.splice(i, 1);
		manual.splice(i, 1);
	};
	const restore = (v: { version: number; content: SiteContent }) => {
		if (dirty && !confirm('Replace what you are editing with this version? Your unsaved changes will be lost.')) return;
		c = structuredClone({ ...siteContent({ ...data.site, content: v.content }) });
		manual = c.pages.map(() => true);
	};
	const count = (s: string, max: number) => `${s.length.toLocaleString()} / ${max.toLocaleString()}`;
</script>

<svelte:head><title>Website · Console</title></svelte:head>

<div class="spread">
	<h1>Website</h1>
	<a class="btn ghost small" href={home} target="_blank" rel="noopener">View the website ↗</a>
</div>
<p class="muted">
	What visitors see at your bank's address before they sign in: a home page, extra pages and your contact details, drawn in your
	<a href="{data.base}/console/branding">branding</a>. Text only. Leave a blank line between paragraphs, start lines with
	<code>- </code> for a list, and <code>## </code> for a heading.
</p>
<Flash {form} />
{#if !gov}<p class="alert">Only governors can publish. You can look.</p>{/if}

<form
	method="POST"
	action="?/publish"
	use:enhance={() => {
		busy = true;
		return async ({ result, update }) => {
			await update({ reset: false });
			if (result.type === 'success') saved = JSON.stringify(c);
			busy = false;
		};
	}}
>
	<input type="hidden" name="content" value={JSON.stringify(c)} />
	<fieldset disabled={!gov}>
		<section class="panel plain">
			<h2>Home page</h2>
			<label for="ht">Headline <span class="muted">{count(c.hero.title, L.heroTitle)}</span></label>
			<input id="ht" bind:value={c.hero.title} maxlength={L.heroTitle} placeholder={t.theme.displayName} />
			<label for="hx">Introduction <span class="muted">{count(c.hero.text, L.heroText)}</span></label>
			<textarea id="hx" rows="3" bind:value={c.hero.text} maxlength={L.heroText}></textarea>

			<h3>Sections</h3>
			<p class="muted">Boxes under the introduction, e.g. "Opening hours", "Fees", "How to open an account". Up to {L.sections}.</p>
			{#each c.sections as s, i (i)}
				<div class="item">
					<div class="spread">
						<b>Section {i + 1}</b>
						<span class="row">
							<button type="button" class="btn ghost small" onclick={() => move(c.sections, i, -1)} disabled={i === 0} aria-label="Move up">↑</button>
							<button type="button" class="btn ghost small" onclick={() => move(c.sections, i, 1)} disabled={i === c.sections.length - 1} aria-label="Move down">↓</button>
							<button type="button" class="btn ghost small" onclick={() => c.sections.splice(i, 1)}>Remove</button>
						</span>
					</div>
					<label for="st{i}">Title</label>
					<input id="st{i}" bind:value={s.title} maxlength={L.sectionTitle} required />
					<label for="sb{i}">Text <span class="muted">{count(s.body, L.sectionBody)}</span></label>
					<textarea id="sb{i}" rows="4" bind:value={s.body} maxlength={L.sectionBody}></textarea>
				</div>
			{/each}
			{#if c.sections.length < L.sections}<button type="button" class="btn ghost small" onclick={addSection}>Add a section</button>{/if}
		</section>

		<section class="panel plain">
			<h2>Notice</h2>
			<p class="muted">A line across the top of every page, e.g. "Closed on 1 January". Leave empty for none.</p>
			<label for="nt">Text <span class="muted">{count(c.notice.text, L.notice)}</span></label>
			<input id="nt" bind:value={c.notice.text} maxlength={L.notice} />
			<label for="nn">Style</label>
			<select id="nn" bind:value={c.notice.tone}>
				<option value="info">Information</option>
				<option value="warn">Warning (yellow)</option>
			</select>
		</section>

		<section class="panel plain">
			<h2>Pages</h2>
			<p class="muted">Extra pages such as "About us", "Fees" or "Rules". Up to {L.pages}. Each has its own address.</p>
			{#each c.pages as p, i (i)}
				{@const problem = slugProblem(p.slug, i)}
				<div class="item">
					<div class="spread">
						<b>{p.title || `Page ${i + 1}`}</b>
						<span class="row">
							<button type="button" class="btn ghost small" onclick={() => { move(c.pages, i, -1); move(manual, i, -1); }} disabled={i === 0} aria-label="Move up">↑</button>
							<button type="button" class="btn ghost small" onclick={() => { move(c.pages, i, 1); move(manual, i, 1); }} disabled={i === c.pages.length - 1} aria-label="Move down">↓</button>
							<button type="button" class="btn ghost small" onclick={() => removePage(i)}>Remove</button>
						</span>
					</div>
					<label for="pt{i}">Title</label>
					<input id="pt{i}" bind:value={p.title} maxlength={L.pageTitle} required oninput={() => { if (!manual[i]) p.slug = slugify(p.title); }} />
					<label for="ps{i}">Address</label>
					<div class="slug"><span class="muted mono">{data.base}/p/</span><input id="ps{i}" class="mono" bind:value={p.slug} maxlength="40" oninput={() => (manual[i] = true)} /></div>
					{#if problem}<p class="bad">{problem}</p>{/if}
					<label class="check"><input type="checkbox" bind:checked={p.in_menu} /> Show in the menu</label>
					<label for="pb{i}">Text <span class="muted">{count(p.body, L.pageBody)}</span></label>
					<textarea id="pb{i}" rows="8" bind:value={p.body} maxlength={L.pageBody}></textarea>
				</div>
			{/each}
			{#if c.pages.length < L.pages}<button type="button" class="btn ghost small" onclick={addPage}>Add a page</button>{/if}
		</section>

		<section class="panel plain">
			<h2>Contact and footer</h2>
			<div class="two">
				<div><label for="ce">Email</label><input id="ce" type="email" bind:value={c.contact.email} maxlength={L.email} /></div>
				<div><label for="cp">Phone</label><input id="cp" bind:value={c.contact.phone} maxlength={L.phone} /></div>
			</div>
			<label for="ca">Address</label>
			<textarea id="ca" rows="2" bind:value={c.contact.address} maxlength={L.address}></textarea>
			<label for="ch">Opening hours</label>
			<textarea id="ch" rows="2" bind:value={c.contact.hours} maxlength={L.hours}></textarea>
			<label class="check"><input type="checkbox" bind:checked={c.show_rate} /> Show today's {data.site.currency?.code} rate on the exchange (when it's listed)</label>
		</section>
	</fieldset>

	{#if gov}
		<div class="bar">
			<span class="muted">{dirty ? 'You have changes that aren\'t published.' : data.site.content_version ? `Version ${data.site.content_version} is live.` : 'Not published yet.'}</span>
			<button class="btn" disabled={busy || !dirty || problems}>{busy ? 'Publishing…' : 'Publish'}</button>
		</div>
	{/if}
</form>

{#if data.history.length}
	<h2>Earlier versions</h2>
	<div class="scroll">
		<table>
			<thead><tr><th>Version</th><th>Published</th><th>By</th><th></th></tr></thead>
			<tbody>
				{#each data.history as h}
					<tr>
						<td>{h.version}{#if h.version === data.site.content_version}{' '}<span class="chip">live</span>{/if}</td>
						<td>{when(h.published_at, t.theme.locale)}</td>
						<td>{h.by ?? 'JEX (starter page)'}</td>
						<td>{#if gov}<button type="button" class="btn ghost small" onclick={() => restore(h)}>Load into editor</button>{/if}</td>
					</tr>
				{/each}
			</tbody>
		</table>
	</div>
{/if}

<style>
	fieldset {
		border: 0;
		padding: 0;
		margin: 0;
		display: grid;
		gap: var(--gap, 16px);
	}
	.item {
		border: 1px solid var(--line, #ddd);
		border-radius: var(--n-radius);
		padding: 12px 14px;
		margin: 10px 0;
	}
	.slug {
		display: flex;
		align-items: center;
		gap: 4px;
	}
	.slug input {
		flex: 1;
	}
	.check {
		display: flex;
		align-items: center;
		gap: 8px;
		font-weight: 400;
	}
	.check input {
		width: auto;
	}
	.two {
		display: grid;
		grid-template-columns: 1fr 1fr;
		gap: 12px;
	}
	.bad {
		color: #b42318;
		font-size: 13.5px;
		margin: 4px 0 0;
	}
	.bar {
		position: sticky;
		bottom: 0;
		display: flex;
		align-items: center;
		justify-content: space-between;
		gap: 12px;
		padding: 12px 14px;
		margin: var(--gap, 16px) 0;
		background: var(--n-surface);
		border: 1px solid var(--line, #ddd);
		border-radius: var(--n-radius);
		box-shadow: 0 -4px 14px rgb(0 0 0 / 0.06);
	}
	@media (max-width: 640px) {
		.two {
			grid-template-columns: 1fr;
		}
	}
</style>
