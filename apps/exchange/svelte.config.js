import nodeAdapter from '@sveltejs/adapter-node';
import vercelAdapter from '@sveltejs/adapter-vercel';
import { vitePreprocess } from '@sveltejs/vite-plugin-svelte';

// Vercel is the primary host (it sets VERCEL=1 during builds). Region cle1 is Ohio,
// next to the database (us-east-2). The Node adapter stays for the Dockerfile, so we can still self-host if ever needed.
const adapter = process.env.VERCEL ? vercelAdapter({ runtime: 'nodejs22.x', regions: ['cle1'] }) : nodeAdapter();

/** @type {import('@sveltejs/kit').Config} */
const config = {
	preprocess: vitePreprocess(),
	kit: { adapter }
};

export default config;
