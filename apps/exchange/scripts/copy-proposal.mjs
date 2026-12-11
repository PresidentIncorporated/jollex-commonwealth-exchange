// Serve docs/proposal.html at /proposal.html. docs/ stays the single source.
import { copyFileSync, mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const src = fileURLToPath(new URL('../../../docs/proposal.html', import.meta.url));
const dest = fileURLToPath(new URL('../static/proposal.html', import.meta.url));
mkdirSync(fileURLToPath(new URL('../static/', import.meta.url)), { recursive: true });
copyFileSync(src, dest);
