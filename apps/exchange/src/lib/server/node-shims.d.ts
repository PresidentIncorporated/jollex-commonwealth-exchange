// The app has no @types/node; these are the only Node APIs it uses (lib/server/bankLink.ts).
declare module 'node:dns/promises' {
	export function lookup(hostname: string, options: { all: true }): Promise<{ address: string; family: number }[]>;
}
declare module 'node:net' {
	export function isIP(input: string): 0 | 4 | 6;
}
