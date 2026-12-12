# CLAUDE.md: Jollex Commonwealth Exchange (JEX)

Shared banking and currency exchange for micronations and their citizens. JEX is a private Jollarian company. It is **not** part of the Jollarian government system: never put JEX data in the Jollarian Federation Supabase project, and never give Jollaria's apps special access. The Jollar Central Bank (JCB) joins as an ordinary "connected" member through the public API.

The plain-language proposal for other micronations is `docs/proposal.html`, also published as a private claude.ai artifact (slug `4c9d485b-eec8-4313-8a25-cd2e600404b1`).

## Commands

```bash
pnpm install
pnpm test               # @jex/core unit tests (node --test, Node >= 22.6 runs .ts directly)
pnpm dev:exchange       # http://localhost:5180  (/theme-preview = branding studio)
pnpm check              # svelte-check / tsc
pnpm build:all
```

## Hosting

- **Vercel** (team Jollarian Federation, project `jollex-commonwealth-exchange`, `prj_LkepwfHCQKxHNEpecWOrge5nEqrX`), kept off the self-hosted TrueNAS/Coolify on purpose. Root directory `apps/exchange`, Node 22, framework SvelteKit.
- Deploy from the repo root: `vercel deploy --prod --scope jollaria` (no Git integration yet).
- **Private:** Vercel Authentication covers every deployment (`ssoProtection: all`). Visitors must be logged into Vercel with access to the team. Turn it off only when JEX goes public.
- `svelte.config.js` uses `adapter-vercel` when `VERCEL=1`, otherwise `adapter-node` (the Dockerfile still works as a fallback). Stay on `@sveltejs/adapter-vercel@6`: v7 needs SvelteKit 3.
- Local `VERCEL=1` builds fail on Windows (symlink EPERM). Let Vercel build.

## Database

Supabase project **Jollex Commonwealth Exchange**, `mcleyukmrgezwgrjyfqf` (us-east-2). It's its own project, separate from the Jollarian Government Projects one. All migrations in `supabase/migrations/` are applied (2026-12-11). A check on the live database confirmed the supply is 1,000,000,000 CWU and that all guards refuse bad writes. The advisor's "RLS enabled, no policy" notes are intentional: tables stay closed and access goes through SECURITY DEFINER functions.

The website reads only `exchange_public_snapshot()` (read-only, granted to anon): CWU totals, members, markets, the public incident record. Amounts come back as strings of minor units. It is called server-side with the **publishable** key (env `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, set on Vercel for all environments and in `apps/exchange/.env` locally). Never put a secret/service-role key in this app. The Supabase MCP auto-declines any DROP, so write additive migrations.

## Layout

```
packages/core/   @jex/core: pure TypeScript, no I/O. Pool maths, tier trading limits, account addresses, nation themes.
apps/exchange/   SvelteKit 2 / Svelte 5. Public site with tabs (routes/(site)/): Overview, Markets, Members, Reserve, Rules, Join, Branding studio. Hosted banks in routes/bank/[nation]/.
                 Light theme from the proposal lives in src/app.css. /proposal.html is copied from docs/ at dev/build time.
supabase/migrations/  Postgres schema (ledger, pools, incidents, branding).
docs/proposal.html    The proposal page.
```

`@jex/core` exports `.ts` source. Apps must list it in **devDependencies** so Vite bundles it (SvelteKit leaves `dependencies` external at runtime, and Node would then have to load `.ts` from node_modules).

## Core rules (decided)

- **Commonwealth Unit (CWU):** the trading-only middle unit. **Exactly 1,000,000,000 ever.** Created once by the genesis entry into the Commonwealth Reserve; the genesis account is locked and a second one can't be created. Citizens never hold CWU; it can't be exchanged for real money. 6 decimals (micro-units in bigint).
- **Pools:** one constant-product pool per member currency against CWU (x·y=k), fee 30 bps kept in the pool. Hybrid: direct pair pools and person-to-person deals (escrowed by JEX) may exist too; the router picks the cheapest route.
- **Safety rule 1:** a pool's `starting_cwu` can never be paid out. Sellers can only take CWU that buyers paid in (`pool_withdrawable_cwu`). `sellCurrency` in `@jex/core` caps payouts the same way. SQL and TS must give identical numbers.
- **Trading limits (no required bond):** paid-in CWU in a pool may not exceed the nation's tier limit: Probation 10,000, Member 100,000, Trusted 1,000,000 CWU. At the cap, buying into the pool pauses. Starting CWU from the Reserve depends on tier (e.g. 50,000 at Probation), with the opening price approved by the committee. Victims are repaid from an **insurance fund** (fee share); a cheating nation owes the fund. A bond is **optional**: held in other members' currencies, it raises the limit sooner and is returned on leaving in good standing.
- **Governance:** General Assembly (every member), Governing Council (founding members hold the seats, no elections, until a new Charter is adopted; plus a non-voting JEX company seat), Membership Committee (admits members, sets tier limits, handles problems; also run by the founding members until the new Charter). **Arbitration has three levels:** Common (1 judge or exchange official; quick rulings on flags within 72 h), Appellate (3 judges from uninvolved members; appeals and complaints between countries), Apex (Governing Council members; final). Any nation or person with a conflict of interest is barred from taking part in that case at every level.
- **Government seizure rule:** if JEX detects a member using government power to take money from JEX (freezing, seizing or taxing JEX's account, blocking or reversing payments, ignoring balance checks), the nation is flagged and its trading is suspended at once. Common Arbitration reviews within 72 hours.
- **JEX holds one real account at every member's bank.** Internally it is split into sub-accounts (`pool`, `escrow`, `custody` per nation, `fees`, `bond`, …) against one `member_bank` contra account, whose negated balance must equal the bank's statement.
- **Report cards:** `incidents` is append-only; appeals are new rows with `supersedes`.
- **Nation branding:** themes are validated JSON (`NationTheme`: palette, allowed fonts, radius, density, layout, labels, locale, symbol). Nations never supply raw CSS, HTML or JS. Text contrast is checked (WCAG 4.5:1). Safety screens (swap/deal confirmations, warnings, fees, trust badges) are locked and not themable. Every published theme is kept in `nation_branding_history`.

## Database rules

- Double-entry: every journal balances to zero **per currency** (deferred constraint trigger). Postings, journal entries and incidents are append-only. Account balances change only through postings (`_guard_account_update`); no overdrafts unless `allow_negative`.
- Amounts are bigint minor units. Watch integer literals in SQL: `1000000000 * 1000000` overflows int4. Cast first (`1000000000::bigint * 1000000`).
- RLS is on everywhere with no policies yet. Clients get access only through SECURITY DEFINER functions (to be written).
- Migrations were tested against PGlite (Postgres in WASM, `@electric-sql/pglite`). That's a quick way to run them without Docker, which isn't installed on this laptop.

## Hosted banks (`/bank/<code>`)

Nations with `membership = 'hosted'` get a full bank on JEX: a citizen site plus a central bank console. It's ported from the standalone features of the Jollarian bank and the JCB console. Features that depend on other government systems (JCC companies/shares, Government Banking, state holdings) are left out.

- **Data:** schema `bank` (not exposed by the Data API, RLS with no policies): `staff`, `customers`, `accounts`, `transfers` (append-only), `actions` (audit, append-only). Migration `20261211000400_hosted_bank.sql`. Balances change only by inserting a transfer. A trigger locks both accounts and refuses overdrafts. Only the `issuance` account may go negative, and money supply = −issuance balance. Mint/burn is governor only.
- **Access:** only through SECURITY DEFINER RPCs that take the nation code: `bank_*` for customers (`bank_site` is anon) and `cb_*` for staff (roles governor > officer > viewer). `jex_setup_hosted_bank(code, governor_email)` is for `jex_admins` only.
- **Separation between nations:** one Supabase Auth user can be a customer or staff at many nations, but every record is keyed by (nation, user). Signing up at one bank creates nothing at another, so a session there shows only that nation's application form. The site uses a per-nation cookie (`jex-bank-<code>`, path `/bank/<code>`, httpOnly), so being signed in at one bank does not sign you in at another. Every RPC re-checks nation membership. Staff can't decide their own application.
- **Signup:** at the nation's bank (email + password), then an application that the central bank approves. There's no citizenship step. Approving opens a checking account.
- **Theme:** one `nation_branding` theme drives both the customer site and the console (`themeToCss(theme, '.bank')`). Governors publish it from Console → Branding. The send-money safety screen (`.safety`) is fixed styling.
- **Addresses:** `CC-CB-##########-KK`, with the same mod 97-10 check digits as `@jex/core` `address.ts`.
- **Sandbox:** nations with `is_sandbox = true` are hidden from the public snapshot and show a banner. XA Aurelia (AUR, 2 dp) and XB Borealis (BOR, 0 dp, own theme) exist for testing. Test logins are in `.env.sandbox.local` (gitignored, never commit).
- **Auth email:** Supabase Auth sends through Resend SMTP (smtp.resend.com:465, sender noreply@jollaria.org, keys in the parent folder's infra-credentials.local.md). The confirmation template is `supabase/email-templates/confirm-signup.html` (token_hash link, works on any device). Site URL https://jex.jollaria.org, redirect `/bank/*/auth/confirm`. Tested end to end 2026-12-12.

Phase 2 (not built): cards, extra account applications, close requests, transaction flags, business banking, notifications, password reset, custom domains per nation.

## Not built yet

Exchange RPCs (swap, deal escrow, balance reconciliation, suspension), the JEX protocol API, the JCB connector in the jollarian-federation repo.
