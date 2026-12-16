<script lang="ts">
	import {
		DEFAULT_THEME,
		THEME_PRESETS,
		applyPreset as withPreset,
		type ThemePreset,
		FONTS,
		RADII,
		DENSITIES,
		LAYOUTS,
		LABEL_KEYS,
		validateTheme,
		themeToCss,
		formatMoney,
		label,
		type NationTheme,
		type Palette,
		type FontKey,
		type LabelKey
	} from '@jex/core';

	const LABEL_DEFAULTS: Record<LabelKey, string> = {
		checking: 'Checking',
		savings: 'Savings',
		business: 'Business',
		wallets: 'Wallets',
		sendAbroad: 'Send abroad',
		swap: 'Swap now',
		dealBoard: 'Deal board'
	};

	// initial: the published theme to start from. publishAction: a form action that saves
	// the theme (the console's ?/publish); without one, Publish just shows the JSON.
	let { initial, publishAction, message }: { initial?: NationTheme; publishAction?: string; message?: string | null } = $props();

	// Starts from the published theme once; later edits stay local until published.
	// svelte-ignore state_referenced_locally
	let theme: NationTheme = $state(structuredClone(initial ?? { ...DEFAULT_THEME, displayName: 'Bank of Nation A', currencySymbol: 'A' }));
	let mode = $state<'light' | 'dark'>('light');
	let saved = $state<string | null>(null);

	const errors = $derived(validateTheme(theme));
	const css = $derived(errors.length ? '' : themeToCss(theme, '.preview'));
	const palette: Palette = $derived(mode === 'dark' && theme.dark ? theme.dark : theme.light);
	const editing: Palette = $derived(mode === 'dark' && theme.dark ? theme.dark : theme.light);

	function setColour(key: keyof Palette, value: string) {
		if (mode === 'dark' && theme.dark) theme.dark[key] = value;
		else theme.light[key] = value;
	}

	const colourKeys: { key: keyof Palette; name: string }[] = [
		{ key: 'primary', name: 'Main colour' },
		{ key: 'onPrimary', name: 'Text on main colour' },
		{ key: 'background', name: 'Background' },
		{ key: 'surface', name: 'Panels' },
		{ key: 'ink', name: 'Text' },
		{ key: 'accent', name: 'Highlight' }
	];

	// A preset changes the look only: name, tagline, symbol, number format and labels stay.
	function applyPreset(p: ThemePreset) {
		theme = withPreset(theme, p);
		if (!theme.dark) mode = 'light';
	}
	const lookOf = (t: NationTheme) =>
		JSON.stringify([t.light, t.dark ?? null, t.headingFont, t.bodyFont, t.radius, t.density, t.layout]);
	const current = $derived(THEME_PRESETS.find((p) => lookOf({ ...theme, ...p.look }) === lookOf(theme))?.name ?? null);

	function toggleDark(on: boolean) {
		theme.dark = on ? structuredClone(DEFAULT_THEME.dark!) : undefined;
		if (!on) mode = 'light';
	}

	function setLabel(k: LabelKey, v: string) {
		const labels = { ...(theme.labels ?? {}) };
		if (v.trim() && v !== LABEL_DEFAULTS[k]) labels[k] = v;
		else delete labels[k];
		theme.labels = labels;
	}

	function publish() {
		// No database connection yet: show the JSON that would be saved to nation_branding.theme.
		saved = JSON.stringify(theme, null, 2);
	}

	const sample = [
		{ name: 'checking' as LabelKey, amount: 1240050n },
		{ name: 'savings' as LabelKey, amount: 8800000n }
	];
	// Readable names for the font keys in the theme.
	const FONT_NAMES: Record<string, string> = {
		inter: 'Inter',
		'space-grotesk': 'Space Grotesk',
		'ibm-plex-sans': 'IBM Plex Sans',
		'source-serif': 'Source Serif',
		merriweather: 'Merriweather',
		'noto-sans': 'Noto Sans',
		system: "The device's own"
	};
</script>

<svelte:head>
	{@html `<style>
	.presets {
		display: grid;
		grid-template-columns: repeat(auto-fill, minmax(118px, 1fr));
		gap: 8px;
		max-height: 340px;
		overflow-y: auto;
		padding: 2px;
	}
	.preset {
		display: flex;
		flex-direction: column;
		align-items: flex-start;
		gap: 3px;
		text-align: left;
		padding: 7px;
		border: 1px solid var(--line, #d7dcda);
		border-radius: 8px;
		background: #fff;
		color: #0b0c0c;
		font: inherit;
		cursor: pointer;
	}
	.preset:hover {
		border-color: #0b0c0c;
	}
	.preset[aria-pressed='true'] {
		border-color: #0a7a45;
		box-shadow: 0 0 0 2px #0a7a45;
	}
	.preset b {
		font-size: 13px;
	}
	.preset small {
		font-size: 11.5px;
		line-height: 1.3;
		color: #55605b;
	}
	.sw {
		display: flex;
		gap: 4px;
		width: 100%;
		padding: 6px;
		border-radius: 5px;
		border: 1px solid rgb(0 0 0 / 0.08);
	}
	.sw i {
		flex: 1;
		height: 16px;
		border-radius: 3px;
	}
	.sw i:first-child {
		flex: 2;
	}
	.hint {
		font-size: 12.5px;
		color: #55605b;
		margin: 2px 0 8px;
	}${css}</style>`}
</svelte:head>

<div class="studio">
	<aside class="editor" aria-label="Theme settings">
		<h1>Branding studio</h1>
		<p class="note">Design your country's banking app. Safety screens (confirmations, warnings, fees, trust badges) always look the same, so citizens can trust them.</p>

		<fieldset>
			<legend>Start from a look</legend>
			<p class="hint">Changes colours, fonts and shape. Your bank's name and wording stay. Adjust anything afterwards.</p>
			<div class="presets">
				{#each THEME_PRESETS as p}
					{@const pal = mode === 'dark' && p.look.dark ? p.look.dark : p.look.light}
					<button type="button" class="preset" aria-pressed={current === p.name} title={p.about} onclick={() => applyPreset(p)}>
						<span class="sw" style="background:{pal.background}">
							<i style="background:{pal.primary}"></i><i style="background:{pal.accent}"></i><i style="background:{pal.surface}"></i>
						</span>
						<b>{p.name}</b>
						<small>{p.about}</small>
					</button>
				{/each}
			</div>
			{#if !current}<p class="hint">Customised.</p>{/if}
		</fieldset>

		<label for="name">Bank name</label>
		<input id="name" bind:value={theme.displayName} maxlength="60" />

		<label for="tagline">Tagline (optional)</label>
		<input id="tagline" value={theme.tagline ?? ''} oninput={(e) => (theme.tagline = e.currentTarget.value || undefined)} maxlength="100" />

		<fieldset>
			<legend>Colours</legend>
			<div class="seg" role="group" aria-label="Palette being edited">
				<button type="button" aria-pressed={mode === 'light'} onclick={() => (mode = 'light')}>Light</button>
				<button type="button" aria-pressed={mode === 'dark'} disabled={!theme.dark} onclick={() => (mode = 'dark')}>Dark</button>
			</div>
			<label class="row"><input type="checkbox" checked={!!theme.dark} onchange={(e) => toggleDark(e.currentTarget.checked)} /> Offer a dark mode</label>
			{#each colourKeys as c}
				<label class="colour" for={'c-' + c.key}>
					<input id={'c-' + c.key} type="color" value={editing[c.key]} oninput={(e) => setColour(c.key, e.currentTarget.value)} />
					{c.name}
				</label>
			{/each}
		</fieldset>

		<div class="two">
			<div>
				<label for="hf">Heading font</label>
				<select id="hf" bind:value={theme.headingFont}>
					{#each Object.keys(FONTS) as f}<option value={f}>{FONT_NAMES[f] ?? f}</option>{/each}
				</select>
			</div>
			<div>
				<label for="bf">Body font</label>
				<select id="bf" bind:value={theme.bodyFont}>
					{#each Object.keys(FONTS) as f}<option value={f}>{FONT_NAMES[f] ?? f}</option>{/each}
				</select>
			</div>
			<div>
				<label for="rad">Corners</label>
				<select id="rad" bind:value={theme.radius}>
					{#each Object.keys(RADII) as r}<option value={r}>{r}</option>{/each}
				</select>
			</div>
			<div>
				<label for="den">Spacing</label>
				<select id="den" bind:value={theme.density}>
					{#each Object.keys(DENSITIES) as d}<option value={d}>{d}</option>{/each}
				</select>
			</div>
			<div>
				<label for="lay">Menu</label>
				<select id="lay" bind:value={theme.layout}>
					{#each LAYOUTS as l}<option value={l}>{l}</option>{/each}
				</select>
			</div>
			<div>
				<label for="loc">Number format</label>
				<select id="loc" bind:value={theme.locale}>
					{#each ['en-US', 'en-GB', 'de-DE', 'fr-FR', 'es-ES', 'pt-BR', 'ja-JP'] as l}<option>{l}</option>{/each}
				</select>
			</div>
			<div>
				<label for="sym">Currency symbol</label>
				<input id="sym" bind:value={theme.currencySymbol} maxlength="4" />
			</div>
			<div>
				<label for="pos">Symbol goes</label>
				<select id="pos" bind:value={theme.symbolPosition}>
					<option value="before">before</option>
					<option value="after">after</option>
				</select>
			</div>
		</div>

		<details>
			<summary>Rename menu items</summary>
			{#each LABEL_KEYS as k}
				<label for={'l-' + k}>{LABEL_DEFAULTS[k]}</label>
				<input id={'l-' + k} value={theme.labels?.[k] ?? LABEL_DEFAULTS[k]} oninput={(e) => setLabel(k, e.currentTarget.value)} maxlength="30" />
			{/each}
		</details>

		{#if errors.length}
			<div class="errors" role="alert">
				<b>Fix these before publishing:</b>
				<ul>{#each errors as e}<li>{e}</li>{/each}</ul>
			</div>
		{/if}
		{#if publishAction}
			<form method="POST" action={publishAction}>
				<input type="hidden" name="theme" value={JSON.stringify(theme)} />
				<button class="publish" disabled={errors.length > 0}>Publish to your bank</button>
			</form>
			{#if message}<p class="note" role="status">{message}</p>{/if}
		{:else}
			<button class="publish" type="button" disabled={errors.length > 0} onclick={publish}>Publish design</button>
		{/if}
		{#if saved}
			<p class="note">Not connected to the database yet. This is what would be saved:</p>
			<pre>{saved}</pre>
		{/if}
	</aside>

	<section class="stage" aria-label="Preview">
		{#if errors.length}
			<p class="note">The preview shows the last valid design.</p>
		{/if}
		<div
			class="preview"
			class:top={theme.layout === 'top-nav'}
			style={mode === 'dark' && theme.dark && !errors.length
				? `--n-primary:${palette.primary};--n-on-primary:${palette.onPrimary};--n-bg:${palette.background};--n-surface:${palette.surface};--n-ink:${palette.ink};--n-accent:${palette.accent}`
				: ''}
		>
			<nav>
				<div class="brand">
					<b>{theme.displayName}</b>
					{#if theme.tagline}<span>{theme.tagline}</span>{/if}
				</div>
				<ul>
					<li class="on">Accounts</li>
					<li>{label(theme, 'wallets', 'Wallets')}</li>
					<li>{label(theme, 'swap', 'Swap now')}</li>
					<li>{label(theme, 'dealBoard', 'Deal board')}</li>
					<li>{label(theme, 'sendAbroad', 'Send abroad')}</li>
				</ul>
			</nav>
			<div class="body">
				<h2>Good morning</h2>
				<div class="cards">
					{#each sample as s}
						<div class="card">
							<span>{label(theme, s.name, LABEL_DEFAULTS[s.name])}</span>
							<b>{formatMoney(theme, s.amount, 2)}</b>
						</div>
					{/each}
				</div>
				<button class="primary" type="button">{label(theme, 'sendAbroad', 'Send abroad')}</button>
				<a href="#top" onclick={(e) => e.preventDefault()}>See all transactions</a>

				<div class="locked" aria-label="Locked JEX safety screen">
					<div class="lk-head">Confirm swap <span>JEX safety screen · not themable</span></div>
					<p>You pay <b>{formatMoney(theme, 50000n, 2)}</b> and get about <b>198.40 B-coins</b>.</p>
					<p class="small">Fee 0.3%. Price held for 60 seconds. Nation B: <span class="trust">Trusted</span></p>
				</div>
			</div>
		</div>
	</section>
</div>

<style>
	.studio {
		display: grid;
		grid-template-columns: minmax(280px, 360px) minmax(0, 1fr);
		min-height: calc(100vh - 110px);
		font: 16px/1.5 Inter, system-ui, sans-serif;
		color: #0b0c0c;
		background: #ffffff;
	}
	.editor {
		padding: 24px 20px;
		border-right: 1px solid #d9dedb;
		background: #f5f7f6;
		overflow-y: auto;
	}
	h1 {
		font: 700 28px/1.1 'Space Grotesk', sans-serif;
		margin: 0 0 8px;
	}
	.note {
		font-size: 14px;
		color: #4a504d;
	}
	label {
		display: block;
		font-weight: 600;
		font-size: 14px;
		margin: 12px 0 4px;
	}
	label.row,
	label.colour {
		display: flex;
		align-items: center;
		gap: 10px;
		font-weight: 400;
	}
	input:not([type]),
	select {
		width: 100%;
		box-sizing: border-box;
		font: 16px Inter, sans-serif;
		padding: 8px 10px;
		border: 1px solid #b9c0bc;
		border-radius: 8px;
		background: #fff;
		min-height: 44px;
	}
	input[type='color'] {
		width: 44px;
		height: 32px;
		border: 1px solid #b9c0bc;
		border-radius: 6px;
		padding: 0;
		background: none;
	}
	fieldset {
		border: 1px solid #d9dedb;
		border-radius: 10px;
		margin: 16px 0 0;
		padding: 10px 14px 14px;
	}
	legend {
		font-weight: 600;
		padding: 0 4px;
	}
	.seg {
		display: flex;
		border: 1px solid #0b0c0c;
		border-radius: 8px;
		overflow: hidden;
	}
	.seg button {
		flex: 1;
		min-height: 36px;
		border: 0;
		background: transparent;
		font: 600 14px Inter, sans-serif;
		cursor: pointer;
	}
	.seg button[aria-pressed='true'] {
		background: #0b0c0c;
		color: #fff;
	}
	.seg button:disabled {
		opacity: 0.4;
		cursor: not-allowed;
	}
	.two {
		display: grid;
		grid-template-columns: 1fr 1fr;
		gap: 0 12px;
	}
	details {
		margin-top: 16px;
	}
	summary {
		font-weight: 600;
		cursor: pointer;
		min-height: 32px;
	}
	.errors {
		margin-top: 16px;
		padding: 12px 14px;
		border-radius: 8px;
		background: #fdecea;
		color: #8a1c12;
		font-size: 14px;
	}
	.errors ul {
		margin: 6px 0 0;
		padding-left: 18px;
	}
	.publish {
		margin-top: 16px;
		width: 100%;
		min-height: 44px;
		border: 0;
		border-radius: 8px;
		background: #0b0c0c;
		color: #fff;
		font: 600 16px Inter, sans-serif;
		cursor: pointer;
	}
	.publish:disabled {
		opacity: 0.4;
		cursor: not-allowed;
	}
	pre {
		font-size: 12px;
		background: #fff;
		border: 1px solid #d9dedb;
		border-radius: 8px;
		padding: 10px;
		overflow-x: auto;
		max-height: 260px;
	}
	button:focus-visible,
	input:focus-visible,
	select:focus-visible,
	summary:focus-visible {
		outline: 3px solid #0a7a45;
		outline-offset: 2px;
	}
	.stage {
		padding: 24px;
		background: #e9eceb;
		min-width: 0;
	}
	/* The settings column is long: keep the preview in view while scrolling it. */
	.stage .preview {
		position: sticky;
		top: 16px;
	}

	/* The nation's app. Everything below reads only the --n-* variables. */
	.preview {
		display: grid;
		grid-template-columns: 220px minmax(0, 1fr);
		min-height: 560px;
		background: var(--n-bg);
		color: var(--n-ink);
		font-family: var(--n-font-body);
		border-radius: var(--n-radius);
		overflow: hidden;
		box-shadow: 0 1px 0 rgba(0, 0, 0, 0.05), 0 8px 30px rgba(0, 0, 0, 0.08);
	}
	.preview.top {
		grid-template-columns: minmax(0, 1fr);
		grid-template-rows: auto 1fr;
	}
	nav {
		background: var(--n-primary);
		color: var(--n-on-primary);
		padding: calc(20px * var(--n-density)) 16px;
	}
	.brand b {
		display: block;
		font: 700 20px/1.15 var(--n-font-heading);
	}
	.brand span {
		font-size: 13px;
		opacity: 0.85;
	}
	nav ul {
		list-style: none;
		margin: 18px 0 0;
		padding: 0;
	}
	nav li {
		padding: calc(9px * var(--n-density)) 10px;
		border-radius: var(--n-radius);
		font-size: 15px;
	}
	nav li.on {
		background: color-mix(in srgb, var(--n-on-primary) 16%, transparent);
		font-weight: 600;
	}
	.top nav {
		display: flex;
		flex-wrap: wrap;
		align-items: center;
		justify-content: space-between;
		gap: 10px 24px;
	}
	.top nav ul {
		display: flex;
		flex-wrap: wrap;
		margin: 0;
		gap: 4px;
	}
	.body {
		padding: calc(28px * var(--n-density)) clamp(16px, 3vw, 32px);
	}
	.body h2 {
		font: 700 28px/1.1 var(--n-font-heading);
		margin: 0 0 16px;
	}
	.cards {
		display: grid;
		grid-template-columns: repeat(auto-fit, minmax(180px, 1fr));
		gap: 12px;
		margin-bottom: 18px;
	}
	.card {
		background: var(--n-surface);
		border-radius: var(--n-radius);
		padding: calc(16px * var(--n-density));
	}
	.card span {
		display: block;
		font-size: 14px;
	}
	.card b {
		font: 700 24px/1.2 var(--n-font-heading);
		white-space: nowrap;
	}
	.primary {
		background: var(--n-primary);
		color: var(--n-on-primary);
		border: 0;
		border-radius: var(--n-radius);
		min-height: 44px;
		padding: 0 18px;
		font: 600 15px var(--n-font-body);
		margin-right: 14px;
	}
	.body a {
		color: var(--n-accent);
		font-weight: 600;
	}

	/* Locked JEX screen: fixed look on every nation's app. */
	.locked {
		margin-top: 28px;
		max-width: 460px;
		background: #ffffff;
		color: #0b0c0c;
		border: 2px solid #0b0c0c;
		border-radius: 12px;
		padding: 14px 16px;
		font: 15px/1.5 Inter, system-ui, sans-serif;
	}
	.lk-head {
		display: flex;
		flex-wrap: wrap;
		justify-content: space-between;
		gap: 4px 12px;
		font: 700 17px 'Space Grotesk', sans-serif;
	}
	.lk-head span {
		font: 12px Inter, sans-serif;
		color: #4a504d;
	}
	.locked p {
		margin: 8px 0 0;
	}
	.locked .small {
		font-size: 13px;
		color: #4a504d;
	}
	.trust {
		background: #b8f5d0;
		color: #0b0c0c;
		padding: 1px 8px;
		border-radius: 99px;
		font-weight: 600;
	}
	@media (max-width: 820px) {
		.studio {
			grid-template-columns: minmax(0, 1fr);
		}
		.stage .preview {
			position: static;
		}
		.editor {
			border-right: 0;
			border-bottom: 1px solid #d9dedb;
		}
		.preview {
			grid-template-columns: minmax(0, 1fr);
		}
		.stage {
			padding: 12px;
		}
	}
</style>
