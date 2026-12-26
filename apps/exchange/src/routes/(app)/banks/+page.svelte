<script lang="ts">
	import { page } from '$app/state';
	import { bankLinkAttrs } from '$lib/bankSite';
	import { logoUrl } from '$lib/logos';

	let { data } = $props();
	// What people would type to get there: bank.jollaria.org, or jex.jollaria.org/bank/xa.
	const shown = (url: string) => (url.startsWith('/') ? page.url.host + url : url.replace(/^https?:\/\//, '').replace(/\/$/, ''));
</script>

<svelte:head><title>Banks · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Banks</h1>
		<p class="lede">Every member country's bank, and where to find it online.</p>

		{#if data.failed}
			<p class="error" role="alert">The list of banks couldn't be loaded. Try again in a moment.</p>
		{:else if data.banks.length === 0}
			<div class="empty"><b>No banks yet</b>They appear here when their country joins.</div>
		{:else}
			<ul class="banks">
				{#each data.banks as b (b.code)}
					<li>
						<span class="sym">{#if logoUrl(data.logos, b.currency_code)}<img src={logoUrl(data.logos, b.currency_code)} alt="" />{:else}{b.code}{/if}</span>
						<div class="who">
							<h2>{b.bank_name}{#if b.is_sandbox}{' '}<span class="pill warn">Test</span>{/if}</h2>
							<p>{b.country}{#if b.currency_code}{' · '}{b.currency_name} ({b.currency_code}){/if}</p>
							{#if b.url}<a class="addr" href={b.url} {...bankLinkAttrs(b.url)}>{shown(b.url)}</a>{:else}<p>No website yet</p>{/if}
						</div>
						{#if b.url}<a class="btn ghost" href={b.url} {...bankLinkAttrs(b.url)} aria-label="Visit {b.bank_name}">Visit{b.url.startsWith('/') ? ' →' : ' ↗'}</a>{/if}
					</li>
				{/each}
			</ul>
		{/if}
	</div>
</section>

<style>
	.banks {
		list-style: none;
		margin: 20px 0 0;
		padding: 0;
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 12px;
	}
	li {
		display: flex;
		flex-wrap: wrap;
		align-items: center;
		gap: 12px 16px;
		padding: 16px;
		border-bottom: 1px solid var(--line);
	}
	li:last-child {
		border-bottom: 0;
	}
	.sym {
		flex: none;
		display: grid;
		place-items: center;
		width: 40px;
		height: 40px;
		border-radius: 50%;
		overflow: hidden;
		background: var(--panel2, var(--bg));
		border: 1px solid var(--line);
		font: 700 14px 'Space Grotesk', sans-serif;
	}
	.sym img {
		width: 100%;
		height: 100%;
		object-fit: cover;
	}
	.who {
		flex: 1 1 200px;
		min-width: 0;
	}
	h2 {
		margin: 0;
		font-size: 17px;
	}
	.who p {
		margin: 2px 0;
		font-size: 14px;
		color: var(--ink2);
	}
	.addr {
		font-size: 14px;
		overflow-wrap: anywhere;
	}
</style>
