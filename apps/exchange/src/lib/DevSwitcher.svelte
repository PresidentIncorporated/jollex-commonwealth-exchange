<script lang="ts">
	// Dev-only test account switcher. Rendered by the root layout only under `vite dev` against
	// the test database (see $lib/server/devLogin.ts); never part of a production page.
	import { onMount } from 'svelte';
	import { DEV_LOGINS } from '$lib/devLogins';

	let { info }: { info: { base: string | null; nation: string | null; email: string | null } } = $props();

	let open = $state(false);
	let small = $state(false);
	let busy = $state<string | null>(null);
	let problem = $state('');
	let custom = $state('');

	const where = $derived(info.base === null ? 'JEX site' : `${(info.nation ?? '').toUpperCase()} bank`);
	const endpoint = $derived(info.base === null ? '/dev-login' : `${info.base}/dev-login`);

	async function become(email: string) {
		busy = email || 'signout';
		problem = '';
		try {
			const res = await fetch(endpoint, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email }) });
			const out = await res.json().catch(() => ({ ok: false, error: `HTTP ${res.status}` }));
			if (!out.ok) throw new Error(out.error ?? 'Sign-in failed');
			location.reload();
		} catch (e) {
			problem = (e as Error).message;
			busy = null;
		}
	}

	onMount(() => {
		small = localStorage.getItem('jex-dev-switcher') === 'small';
		// Alt+Shift+1…9 = that login, Alt+Shift+0 = sign out, Alt+Shift+L = open/close.
		const onKey = (e: KeyboardEvent) => {
			if (!e.altKey || !e.shiftKey || e.ctrlKey || e.metaKey) return;
			const d = /^Digit(\d)$/.exec(e.code)?.[1];
			if (d === '0') become('');
			else if (d && DEV_LOGINS[Number(d) - 1]) become(DEV_LOGINS[Number(d) - 1].email);
			else if (e.code === 'KeyL') open = !open;
			else return;
			e.preventDefault();
		};
		addEventListener('keydown', onKey);
		return () => removeEventListener('keydown', onKey);
	});

	function setSmall(v: boolean) {
		small = v;
		open = false;
		localStorage.setItem('jex-dev-switcher', v ? 'small' : 'full');
	}
</script>

<div class="dev-switcher" class:small>
	{#if open}
		<div class="panel" role="dialog" aria-label="Test logins">
			<div class="head">
				<b>Test logins</b>
				<span>signing in at the {where}</span>
			</div>
			<ul>
				{#each DEV_LOGINS as l, i}
					<li>
						<button class:current={info.email === l.email} disabled={!!busy} onclick={() => become(l.email)}>
							<span class="email">{l.email}</span>
							<span class="who">{l.who}</span>
							{#if i < 9}<kbd>Alt+Shift+{i + 1}</kbd>{/if}
						</button>
					</li>
				{/each}
				<li>
					<button class="out" disabled={!!busy || !info.email} onclick={() => become('')}>
						<span class="email">Sign out</span><span class="who">this {info.base === null ? 'site' : 'bank'} only</span><kbd>Alt+Shift+0</kbd>
					</button>
				</li>
			</ul>
			<form onsubmit={(e) => { e.preventDefault(); if (custom.trim()) become(custom.trim()); }}>
				<input bind:value={custom} type="email" placeholder="Other login (password sandbox-pass-1)" aria-label="Other test login email" />
				<button disabled={!!busy || !custom.trim()}>Go</button>
			</form>
			{#if problem}<p class="problem" role="alert">{problem}</p>{/if}
			<div class="foot">
				<span>Alt+Shift+L opens this · dev + test DB only</span>
				<button class="link" onclick={() => setSmall(true)}>Shrink</button>
			</div>
		</div>
	{/if}
	<button class="pill" onclick={() => (small ? setSmall(false) : (open = !open))} aria-expanded={open} title="Switch test login (Alt+Shift+L)">
		<span aria-hidden="true">🧪</span>
		{#if !small}
			<span>{busy ? 'Switching…' : (info.email ?? 'signed out')}</span>
			<span class="where">{where}</span>
		{/if}
	</button>
</div>

<style>
	.dev-switcher {
		position: fixed;
		right: 12px;
		bottom: 12px;
		z-index: 2147483000;
		display: flex;
		flex-direction: column;
		align-items: flex-end;
		gap: 8px;
		font: 13px/1.35 system-ui, -apple-system, 'Segoe UI', sans-serif;
		color: #e8ecf1;
	}
	.pill {
		display: flex;
		align-items: center;
		gap: 8px;
		padding: 7px 12px;
		border: 1px solid #3a4250;
		border-radius: 999px;
		background: #161b22ee;
		color: inherit;
		font: inherit;
		cursor: pointer;
		box-shadow: 0 4px 14px rgb(0 0 0 / 0.3);
	}
	.small .pill {
		padding: 6px 8px;
		opacity: 0.6;
	}
	.pill:hover {
		opacity: 1;
		border-color: #f0b429;
	}
	.where {
		color: #f0b429;
		font-size: 11px;
		text-transform: uppercase;
		letter-spacing: 0.04em;
	}
	.panel {
		width: 330px;
		max-width: calc(100vw - 24px);
		padding: 12px;
		border: 1px solid #3a4250;
		border-radius: 12px;
		background: #161b22;
		box-shadow: 0 10px 30px rgb(0 0 0 / 0.4);
	}
	.head {
		display: flex;
		justify-content: space-between;
		align-items: baseline;
		gap: 8px;
		margin-bottom: 8px;
	}
	.head span,
	.foot {
		color: #9aa4b2;
		font-size: 12px;
	}
	ul {
		list-style: none;
		margin: 0;
		padding: 0;
		display: grid;
		gap: 4px;
		max-height: min(52vh, 460px);
		overflow-y: auto;
	}
	ul button {
		width: 100%;
		display: grid;
		grid-template-columns: 1fr auto;
		gap: 0 8px;
		text-align: left;
		padding: 7px 9px;
		border: 1px solid transparent;
		border-radius: 8px;
		background: #1f2630;
		color: inherit;
		font: inherit;
		cursor: pointer;
	}
	ul button:hover:not(:disabled) {
		border-color: #f0b429;
	}
	ul button.current {
		border-color: #3fb950;
		background: #17311f;
	}
	ul button:disabled {
		cursor: default;
		opacity: 0.55;
	}
	ul button.current:disabled {
		opacity: 1;
	}
	.email {
		font-weight: 600;
	}
	.who {
		grid-column: 1;
		color: #9aa4b2;
		font-size: 12px;
	}
	kbd {
		grid-column: 2;
		grid-row: 1 / span 2;
		align-self: center;
		color: #9aa4b2;
		font: 11px ui-monospace, monospace;
	}
	.out .email {
		color: #ff7b72;
	}
	form {
		display: flex;
		gap: 6px;
		margin-top: 8px;
	}
	form input {
		flex: 1;
		min-width: 0;
		padding: 6px 8px;
		border: 1px solid #3a4250;
		border-radius: 8px;
		background: #0d1117;
		color: inherit;
		font: inherit;
	}
	form button {
		padding: 6px 12px;
		border: 0;
		border-radius: 8px;
		background: #f0b429;
		color: #161b22;
		font: inherit;
		font-weight: 700;
		cursor: pointer;
	}
	form button:disabled {
		opacity: 0.5;
		cursor: default;
	}
	.problem {
		margin: 8px 0 0;
		color: #ff7b72;
	}
	.foot {
		display: flex;
		justify-content: space-between;
		margin-top: 10px;
	}
	.link {
		border: 0;
		background: none;
		color: #9aa4b2;
		font: inherit;
		text-decoration: underline;
		cursor: pointer;
		padding: 0;
	}
</style>
