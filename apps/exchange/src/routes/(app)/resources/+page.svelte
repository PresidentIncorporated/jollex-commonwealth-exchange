<script lang="ts">
	let { data } = $props();

	type Item = { href: string; title: string; text: string; tag?: string };
	const groups: { title: string; items: Item[] }[] = $derived([
		{
			title: 'Membership',
			items: [
				data.hasOpenApplication
					? { href: '/account', title: 'Your application', text: 'See where your application is and any note from the Membership Committee.', tag: 'In review' }
					: { href: '/apply', title: 'Apply to join', text: "Apply for your country to join JEX. It takes about 10 minutes; you'll need your currency's name and code." },
				{ href: '/join', title: 'What a country needs', text: 'Requirements for joining and what happens, step by step, once a country is approved.' },
				{ href: '/rules', title: 'Rules', text: 'Who is in charge, the safety rules, trading limits, and what happens when something goes wrong.' }
			]
		},
		{
			title: 'For central banks',
			items: [
				{ href: '/developers', title: 'API documentation', text: 'Connect your central bank to JEX: exchange rates, quotes, your profile and balance statements.' },
				{ href: '/theme-preview', title: 'Branding studio', text: 'Design how your hosted bank looks: colours, fonts and wording.' }
			]
		},
		{
			title: 'The exchange',
			items: [
				{ href: '/markets', title: 'Markets and exchange rates', text: 'Every jar, its price in CWU, and what each currency buys in the others.' },
				{ href: '/members', title: 'Members and report cards', text: "Member countries, their level, and their public record." },
				{ href: '/reserve', title: 'The Commonwealth Unit', text: 'How the CWU works and a live check of the 1,000,000,000 total.' }
			]
		}
	]);
</script>

<svelte:head><title>Resources · JEX</title></svelte:head>

<section class="band">
	<div class="wrap">
		<h1>Resources</h1>
		<p class="lede">Everything you need in one place.</p>
		{#each groups as g}
			<h2>{g.title}</h2>
			<div class="grid">
				{#each g.items as it}
					<a class="res" href={it.href}>
						<b>{it.title}{#if it.tag} <span class="pill">{it.tag}</span>{/if}</b>
						<span>{it.text}</span>
					</a>
				{/each}
			</div>
		{/each}
	</div>
</section>

<style>
	h2 {
		margin-top: 28px;
	}
	.grid {
		display: grid;
		grid-template-columns: repeat(auto-fill, minmax(min(100%, 280px), 1fr));
		gap: 12px;
	}
	.res {
		display: grid;
		gap: 6px;
		align-content: start;
		padding: 16px 18px;
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 14px;
		color: var(--ink);
		text-decoration: none;
	}
	.res:hover {
		border-color: var(--acc);
	}
	.res span {
		color: var(--ink2);
		font-size: 15px;
	}
</style>
