# CLAUDE.md: Jollex Commonwealth Exchange (JEX)

Shared banking and currency exchange for micronations and their citizens. JEX is a private Jollarian company. It is **not** part of the Jollarian government system: never put JEX data in the Jollarian Federation Supabase project, and never give Jollaria's apps special access. The Jollar Central Bank (JCB) joins as an ordinary "connected" member through the public API.

The proposal's content now lives on the site itself: each section is a component in `apps/exchange/src/lib/proposal/` (styles in `proposal.css`), placed on the tab where it belongs (Overview, Markets, Reserve, Members, Rules, Join, Branding studio). `/proposal.html` redirects to `/`. `docs/proposal.html` is kept as a standalone page and private claude.ai artifact (slug `4c9d485b-eec8-4313-8a25-cd2e600404b1`); when rules change, update the site components (and the doc if it's still being shared). Widget scripts must not name a variable `$` (it clashes with Svelte's compiled code).

## Commands

```bash
pnpm install
pnpm test               # @jex/core unit tests (node --test, Node >= 22.6 runs .ts directly)
pnpm dev:exchange       # http://localhost:5180  (/theme-preview = branding studio)
pnpm check              # svelte-check / tsc
pnpm build:all

# Test database on the TrueNAS server (same approach as jollarian-federation; never Docker on the laptop)
pnpm nas:start          # copy supabase/ to the server, start the stack (ports 563xx), write apps/exchange/.env.localdb.local
pnpm dev:exchange:nas   # site on :5180 against the test DB (--strictPort: fails instead of silently moving ports)
pnpm nas:up | nas:reset | nas:stop | nas:status
```

**Test login switcher:** under `pnpm dev:exchange:nas` a 🧪 pill sits bottom-right on every page: click it (or Alt+Shift+L) and pick a test login, or press Alt+Shift+1…5 (0 = sign out). It signs in at wherever you are (the JEX site or that bank, each has its own login) and reloads the page. Logins are listed in `$lib/devLogins.ts`. It only exists under `vite dev` against a non-hosted database (`devLoginsEnabled()` in `$lib/server/devLogin.ts`); the endpoints (`/dev-login`, `/bank/<code>/dev-login`) return 404 otherwise, and the root layout imports the panel dynamically, so production bundles contain none of it.

Test DB: Studio http://100.115.213.114:56323, Mailpit http://100.115.213.114:56324 (signup emails). `supabase/seed.sql` creates the sandbox nations XA Aurelia and XB Borealis plus test logins (password `sandbox-pass-1`): admin@jex.test (JEX admin), governor@aurelia.test, alice@aurelia.test, bob@aurelia.test (XB governor), rep@nordmark.test (has an application). **Test data lives only there, never in production.** `supabase/config.toml` is only for this local stack.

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
                 Light theme from the proposal lives in src/app.css; proposal sections in src/lib/proposal/.
supabase/migrations/  Postgres schema (ledger, pools, incidents, branding).
docs/proposal.html    The proposal page.
```

`@jex/core` exports `.ts` source. Apps must list it in **devDependencies** so Vite bundles it (SvelteKit leaves `dependencies` external at runtime, and Node would then have to load `.ts` from node_modules).

## Core rules (decided)

- **Commonwealth Unit (CWU):** the trading-only middle unit. **Exactly 1,000,000,000 ever.** Created once by the genesis entry into the Commonwealth Reserve; the genesis account is locked and a second one can't be created. Citizens never hold CWU; it can't be exchanged for real money. 6 decimals (micro-units in bigint).
- **Pools:** one constant-product pool per member currency against CWU (x·y=k), fee 30 bps kept in the pool. Hybrid: direct pair pools and person-to-person deals (escrowed by JEX) may exist too; the router picks the cheapest route.
- **Safety rule 1 (25% release, decided 2026-12-15):** sellers may take the CWU buyers paid in plus a quarter of the jar's `starting_cwu`; the jar never drops below the floor `start − 25%` (`cwuFloor`, `withdrawableCwu` in `@jex/core`; `_jex_cwu_floor`, `pool_withdrawable_cwu` in SQL). Sales past that are refused as capped. SQL and TS must give identical numbers (`_jex_amm_sell/_jex_amm_buy` mirror `amm.ts`).
- **Jars open 1:1:** starting CWU always equals the country money put in (max 1,000,000); open/resize take `p_starting_cwu`/`p_cwu` null or equal to the amount.
- **Trading limits (no required bond):** paid-in CWU in a pool may not exceed the nation's tier limit: Member 100,000 (where new members start), Trusted 1,000,000, Probation 10,000 (a step down after warnings) CWU. At the cap, buying into the pool pauses. The tier limit counts paid-in CWU (`paidInCwu` = above start). Victims are repaid from an **insurance fund** (fee share); a cheating nation owes the fund. A bond is **optional**: held in other members' currencies, it raises the limit sooner and is returned on leaving in good standing.
- **Governance:** The Governing Council makes the decisions (founding members hold the seats, no elections; plus a non-voting JEX company seat; Charter changes and removing a member need 2 in 3). The General Assembly (every member) talks and advises but does not vote on matters for now. The Membership Committee (admits members, sets tier limits, handles problems) is made up of members appointed by the Governing Council. **Arbitration has three levels:** Common (1 judge or exchange official; quick rulings on flags within 72 h), Appellate (3 judges from uninvolved members; appeals and complaints between countries), Apex (Governing Council members; final). Any nation or person with a conflict of interest is barred from taking part in that case at every level.
- **Government seizure rule:** if JEX detects a member using government power to take money from JEX (freezing, seizing or taxing JEX's account, blocking or reversing payments, ignoring balance checks), the nation is flagged and its trading is suspended at once. Common Arbitration reviews within 72 hours.
- **JEX holds one real account at every member's bank.** Internally it is split into sub-accounts (`pool`, `escrow`, `custody` per nation, `fees`, `bond`, …) against one `member_bank` contra account, whose negated balance must equal the bank's statement.
- **Report cards:** `incidents` is append-only; appeals are new rows with `supersedes`.
- **Nation branding:** 15 ready-made looks in `THEME_PRESETS` (`@jex/core` presets.ts; a test checks each passes `validateTheme`, dark included; applying one keeps the bank's name, symbol, format and labels). Themes are validated JSON (`NationTheme`: palette, allowed fonts, radius, density, layout, labels, locale, symbol). Nations never supply raw CSS, HTML or JS. Text contrast is checked (WCAG 4.5:1). Safety screens (swap/deal confirmations, warnings, fees, trust badges) are locked and not themable. Every published theme is kept in `nation_branding_history`.

## Database rules

- Double-entry: every journal balances to zero **per currency** (deferred constraint trigger). Postings, journal entries and incidents are append-only. Account balances change only through postings (`_guard_account_update`); no overdrafts unless `allow_negative`.
- Amounts are bigint minor units. Watch integer literals in SQL: `1000000000 * 1000000` overflows int4. Cast first (`1000000000::bigint * 1000000`).
- RLS is on everywhere with no policies yet. Clients get access only through SECURITY DEFINER functions (to be written).
- Migrations were tested against PGlite (Postgres in WASM, `@electric-sql/pglite`). That's a quick way to run them without Docker, which isn't installed on this laptop.

## JEX site login and membership applications

- The JEX site has its own login (cookie `jex-site`, path `/`), separate from every bank's (`jex-bank-<code>`, path `/bank/<code>`). Routes: `/signin`, `/signup`, `/auth/confirm`, `/signout` in `routes/(site)/`.
- **Public exchange view:** the public site has an "Exchange" tab → `/exchange`. `/exchange` and `/exchange/[code]` are the only `(app)` pages visitors can open (read-only: `(app)/+layout.server.ts` uses `siteMe` for them, `requireMe` elsewhere; `data.user` is null). Signed out, those pages use the public site's header, tabs and footer (`$lib/components/SiteHeader.svelte` / `SiteFooter.svelte`, shared with `(site)/+layout.svelte`; `.jx-app.visitor` keeps public heading sizes), the page is titled "Exchange", and swap buttons become "Sign in to swap". Signed in, they're the exchange terminal as before.
- **Bank site links:** `exchange_bank_sites()` (anon; migration `20261217000300`) maps nation code → its bank on the web: hosted (set up) → `/bank/<code>`, connected → `nations.bank_website` (set on Your country → Bank website, `jex_country_set_bank_website`; JF = https://bank.jollaria.org). Used by the exchange table ("Bank ↗"), the currency page and Members (`$lib/server/bankSites.ts`, `$lib/bankSite.ts`).
- Signed-in pages live in `routes/(app)/`, styled as a light exchange site (colour variables set on `body:has(.jx-app)` in `(app)/+layout.svelte`). Header: Markets (`/exchange`, sortable table with 24h change and sparklines), `/exchange/[code]` (price chart `PriceChart.svelte` + swap ticket), Swap (`/swap`, `SwapPanel.svelte` quotes in the browser with `quoteCrossSwap`, then starts a swap; see Swaps below), Admin → Swaps, Portfolio (`/account`: your countries, applications, market list), Resources; chips for Your country (`/country/[code]`), Admin (`/admin`) and Status. A ticker tape under the header comes from `exchange_tickers()` (layout load). Sign-in lands on `/exchange` (`safeNext`).
- **Country console** `/country/[code]` (representatives in `nation_reps`, hosted governors, admins; `jex_country`): listing checklist, central bank connection (Save and test), API keys (`jex_country_issue/revoke_api_key`, max 5), balance statements, reps. `jex_me` returns `countries`.
- **Exchange admin** `/admin` has sub-tabs (`admin/+layout.svelte`, helpers in `$lib/server/admin.ts`): Overview (needs-attention list, road to listing), Countries (add with rep email and test flag, "Make live" / "Mark as test" per row via `jex_admin_set_sandbox`, also on each country page for admins (migration `20261212000500`), reps `jex_admin_set_rep`, levels, hosted bank setup), Jars (open/pause; shows each currency's listing blocker), Applications (`/admin/applications[/id]`), Connections (`jex_admin_links`, API keys, statements). Team is on `/status#team`. Old `/admin/exchange` and `/admin/<id>` redirect. **Edit a country** (Countries → Edit on its row; migration `20261224000000`, `jex_admin_edit_nation`, logged as `country_edited`): names and symbol always; currency code, decimal places and banking mode only while `_jex_currency_in_use` is null (no jar, postings, swaps, deposits or hosted-bank payments; `jex_admin_nation_locks` feeds the form); hosted → connected also needs no hosted bank set up. The country code never changes.
- **One-click connect** (`$lib/server/oneClick.ts`, like "connect your domain" at a DNS provider): for banks in `oneClickBank()` (only JF → the Jollar Central Bank so far; env `JCB_ORIGIN` points dev at a local JCB, e.g. `http://localhost:5174` in `.env.localdb.local`) the Central bank connection panel shows "Connect with the …". Action `?/connect` sets cookie `jex-connect` (state + PKCE verifier, path `/country/<code>/connect`, 10 min) and redirects to the bank's console (`/jex-link/authorize`); the bank sends the browser back to `/country/<code>/connect` (`connect/+server.ts`), which swaps the code for the key at `{bank}/jex/v1/connect/token`, saves the link with `jex_country_set_link` and runs the connection test, then shows `?connect=ok|tested|cancelled|failed`. The JCB only returns codes to `https://jex.jollaria.org` or `http://localhost:5180`. Other connected banks use the manual form.
- **Bank links** (migration `20261212000400_bank_links.sql`): every connected bank must serve the JEX Bank Protocol jex-bank/2 (v1 still passes the test but can't do swaps) (spec in `docs/api.md` and `/developers#bank-protocol`). A jar can only open after a passing connection test in the last 24 h and JEX's account at the bank must hold **exactly** the books' amount (`_jex_listing_blocker`; before a jar exists it only needs the money to be there). Tests run server-side (`$lib/server/bankLink.ts`) and are recorded with `JEX_SERVER_SECRET` (Vercel env, all environments; only its SHA-256 is in `jex_server_keys`; test DB secret is in seed.sql). The JCB serves the protocol at https://jcb.jollaria.org/jex/v1 (JCB console → JEX link).
- Admin functions (migration `20261212000100`, used by the admin sub-tabs) are `jex_admin_add_nation`, `jex_admin_open_pool` (country money from the `member_bank` contra account, starting CWU from the Reserve, journal kind `pool_open`), `jex_admin_set_pool_status` (pausing needs a reason), `jex_admin_set_tier` (suspending needs a reason) and `jex_setup_hosted_bank`. Rates and jars are on `/exchange` (cross rates: `$lib/rates.ts` + `CrossRates.svelte`, jar table `MarketsTable.svelte`, both also on public Markets). The seed opens AUR and BOR jars in the test DB.

## Jar sizes, ledger, pictures, removal (migrations `20261214000000`, `20261214000100`)

- **Set size:** every jar has `set_currency` + `starting_cwu`. `_jex_jar_at_set_size(pool)` says whether trades have moved it. A live country can't go back to test (`jex_admin_set_sandbox`) while its jar isn't at its set size.
- **Resize** (`jex_admin_resize_pool`, only while at set size) and **Restore** (`jex_admin_restore_pool`) on Admin → Jars. Both need a reason (≥5 chars) and post an `adjustment` journal between `member_bank` and the CWU Reserve (`_jex_move_jar`); adding country money checks `_jex_listing_blocker` (fresh connection test + enough money).
- **Admin → Ledger** (`/admin/ledger`): journal entries (`jex_admin_ledger`), account balances (`jex_admin_accounts`) and the activity log (`jex_admin_activity`, table `jex_admin_actions`, append-only, filled by `_jex_log` and triggers on nations/pools/reps).
- **Currency pictures:** `currency_logos` (PNG/JPEG/WebP/GIF checked by magic bytes, ≤256 KB, no SVG), set on the country page (`jex_country_set_logo`), served by `/logo/[code]` with nosniff + CSP; `currency_logo_versions()` feeds the ticker, Markets badges and the country header.
- **Price-drop flag:** Admin → Overview lists any open jar whose price fell 25% or more in 24 hours (`DROP_FLAG` in `admin/+page.svelte`, from `exchange_tickers`). It only flags; pausing stays a person's decision. Most anti-cheating rules are an honour system enforced by the charter, review and arbitration.
- **Masked emails:** `jex_country` shows representatives as "you" or `re•••@domain` (`_jex_mask_email`).
- **Remove a test country** (Admin → Countries, type the code): `jex_admin_remove_country` deletes everything for that country and gives its starting CWU back to the Reserve. It works by setting `jex.purge = on`, which the append-only guards allow only for the postgres role. Migration `20261214000100` contains deletes, so the Supabase MCP refuses it: it is run by hand in the SQL editor.

## Status page (`/status`)

For JEX developers and digital maintainers (migration `20261212000300_ops_status.sql`). Table `jex_maintainers`; `_jex_is_maintainer()` = admin or maintainer; `jex_me` returns `is_maintainer`. Admins add/remove maintainers on the page (`jex_admin_set_maintainer`). Maintainers can only look; money, members and keys stay admin-only.

`jex_ops_status()` gives ledger checks (CWU total excluding genesis = 1,000,000,000, balanced journals, no overdrafts, jars at or above starting CWU, hosted bank ledgers sum to zero, guard triggers enabled), API usage, each connected member (keys, last use, last statement vs ledger) and each hosted bank (staff, customers, money supply, activity, theme). The page also times live checks of the database, Supabase Auth health, the public snapshot and `/api/v1/rates`, and shows deployment info.

## JEX API (v1)

Docs: public page `/developers` (tab "API") and `docs/api.md`; keep both in step. Routes in `src/routes/api/v1/` (hooks skip all session handling for `/api/`). Migration `20261212000200_nation_api.sql`.

- `GET /rates`, `GET /quote?from&to&amount` are public (from the public snapshot; quotes use `quoteCrossSwap` from `@jex/core` and check the `to` country's trading limit).
- `GET /nation`, `POST /statements` need `Authorization: Bearer jex_<64 hex>`. Keys: table `api_keys` (SHA-256 hash + 12-char prefix only; shown once; max 5 active per nation), issued by admins on Exchange admin. The server calls `jex_api_*` with the publishable key; those functions check the key themselves (`_jex_api_nation`).
- Statements (`bank_statements`, append-only, max 60/hour) compare what the central bank says JEX's account holds with `-member_bank` balance.
- Amounts are strings in whole units in requests/top-level responses; inside `jar`/`jex_account` they are minor units. v2 (not built): swaps, transfers, deals, webhooks.
- Vercel Authentication still covers the whole site, so outside servers can't reach the API until that's turned off.
- Countries apply at `/apply` (table `membership_applications`, migration `20261212000000`). One open application per login. Only `jex_admins` can list and review them (`jex_admin_*` RPCs); declining needs a reason. Approving does not create the nation yet: onboarding is manual.
- New nations start at tier `member` (DB default). Personal pages send `cache-control: private, no-store`; there is no edge caching of public pages because the header shows who is signed in.

## Hosted banks (`/bank/<code>`)

Nations with `membership = 'hosted'` get a full bank on JEX: a citizen site plus a central bank console. It's ported from the standalone features of the Jollarian bank and the JCB console. Features that depend on other government systems (JCC companies/shares, Government Banking, state holdings) are left out.

- **Data:** schema `bank` (not exposed by the Data API, RLS with no policies): `staff`, `customers`, `accounts`, `transfers` (append-only), `actions` (audit, append-only). Migration `20261211000400_hosted_bank.sql`. Balances change only by inserting a transfer. A trigger locks both accounts and refuses overdrafts. Only the `issuance` account may go negative, and money supply = −issuance balance. Mint/burn is governor only.
- **Access:** only through SECURITY DEFINER RPCs that take the nation code: `bank_*` for customers (`bank_site` is anon) and `cb_*` for staff (roles governor > officer > viewer). `jex_setup_hosted_bank(code, governor_email)` is for `jex_admins` only.
- **Separation between nations:** one Supabase Auth user can be a customer or staff at many nations, but every record is keyed by (nation, user). Signing up at one bank creates nothing at another, so a session there shows only that nation's application form. The site uses a per-nation cookie (`jex-bank-<code>`, path `/bank/<code>`, httpOnly), so being signed in at one bank does not sign you in at another. Every RPC re-checks nation membership. Staff can't decide their own application.
- **Signup:** at the nation's bank (email + password), then an application that the central bank approves. There's no citizenship step. Approving opens a checking account.
- **Theme:** one `nation_branding` theme drives both the customer site and the console (`themeToCss(theme, '.bank')`). Governors publish it from Console → Branding. The send-money safety screen (`.safety`) is fixed styling.
- **Addresses:** `CC-CB-##########-KK`, with the same mod 97-10 check digits as `@jex/core` `address.ts`.
- **Sandbox:** nations with `is_sandbox = true` are hidden from the public snapshot and show a banner. The sandbox nations exist only in the TrueNAS test DB (seed.sql).
- **Auth email:** Supabase Auth sends through Resend SMTP (smtp.resend.com:465, sender noreply@jollaria.org, keys in the parent folder's infra-credentials.local.md). The confirmation template is `supabase/email-templates/confirm-signup.html` (token_hash link, works on any device). Site URL https://jex.jollaria.org, redirect `/bank/*/auth/confirm`. Tested end to end 2026-12-12.

**Self-serve setup and websites** (migration `20261215235658_bank_sites.sql`):
- A representative of a hosted country sets up its bank on Your country ("Set up our bank", `jex_country_setup_bank`; governor = themselves or another login's email; running it again adds a governor). It creates the system accounts and a starter website. Admins can still use `jex_setup_hosted_bank`.
- **Public website:** signed-out visitors to `/bank/<code>` see the bank's site (`PublicSite.svelte`, `PublicHome.svelte`): headline, intro, up to 8 home sections, a notice bar, up to 8 extra pages at `/bank/<code>/p/<slug>`, contact footer and today's rate. Everything else still needs a login. Signing out returns to the website.
- **Console → Website** (governors publish, other staff look): `cb_publish_site`, checked and cleaned by `bank._site_clean` (text only, limits, reserved slugs). Stored in `bank.site_content`; every version kept in `bank.site_history` (append-only, `cb_site_history`, "Load into editor"). Text is drawn by `TextBlocks.svelte`, never as HTML: blank line = new paragraph, `- ` = list, `## ` = heading.
- **Addresses:** bank links are built from `data.base` / `data.home` (server: `bankBase()`/`bankHome()` in `$lib/server/bank.ts`, `locals.bankBase`). Never hard-code `/bank/<code>`. Set env `PUBLIC_BANK_DOMAIN` (e.g. `banks.example.org`) and each bank is also served at `<code>.banks.example.org` (`src/hooks.ts` reroute + `$lib/bankHost.ts`; cookie path `/` on its own host). Unset = path addresses only. Tested locally with `PUBLIC_BANK_DOMAIN=localhost` → `http://xc.localhost:5180`. Going live with it also needs wildcard DNS + the domain on Vercel, and `https://*.<domain>/**` in Supabase Auth's redirect URLs (signup confirmations).

**Bank services** (migration `20261216002618_bank_services.sql`, on a par with the NBJ/JCB minus government-only parts):
- **Customers → Cards & requests** (`/services`, `bank_services`): ask for a debit card, another account (max 6) or to close an empty one (`bank_request`, one pending of a kind per account; `bank_request_withdraw`); cards (`bank.cards`, 16-digit Luhn numbers starting with 7, max 3 per account, 4-year expiry) can be frozen/unfrozen by their owner (`bank_card_set_frozen`; a card the bank froze stays frozen) and the full number shown on request (`bank_card_reveal`).
- **Account page:** "Report" on any payment (`bank_flag` → `bank.flags`) and "Download a statement" CSV (`accounts/[id]/statement/+server.ts` from `bank_statement`: opening, running and closing balance; text cells defused against spreadsheet formulas; the form needs `data-sveltekit-reload`).
- **Password reset:** "Forgot your password?" on signin → `/forgot` (`resetPasswordForEmail`, redirect `{base}/auth/confirm`, never says whether the email exists) → `/reset`. `auth/confirm` sends `type=recovery` links, or PKCE links when the `jex-reset` cookie is set, to `/reset`. Template `supabase/email-templates/reset-password.html` (token_hash link, works on any device) must also be pasted into Supabase → Auth → Emails → "Reset password" for production.
- **Console:** Requests (`cb_queues`: requests to approve/decline with `cb_request_decide`, reported payments answered with `cb_flag_resolve`, last 30 days decided), Monitoring (governors set large-payment / payments-per-24h / volume-per-24h rules, `cb_monitor_set`; trigger `transfers_monitor` raises `bank.alerts` on customer payments, which still go through; dismiss or freeze the account with `cb_alert_decide`), Cards (`cb_cards`, `cb_card_issue`, `cb_card_set_status`), overview figures from `cb_insights` (7-day payments, queues, busiest accounts, largest balances, frozen accounts; also the nav badges), customer page cards/requests/reports (`cb_customer_services`).
- New tables cascade from accounts/transfers/customers, so `jex_admin_remove_country` still works.

**Leaders, account names and order** (migrations `20261217000000`–`000200`):
- Governors, officers and the country's representatives get an active customer record and a checking account automatically (triggers on `bank.staff`, `nation_reps` and the bank's `issuance` account; `bank._ensure_leader_account`). Pending/declined applications are approved; frozen/closed are left alone; viewers are not included. The name comes from their membership application, else their email.
- With more than one account, accounts are named "Checking ••8055" (last four digits; `accountName()` in `$lib/bank/accounts.ts`). Customers reorder them on Overview → "Arrange accounts" (`bank_order_accounts`, stored in `bank.accounts.position`; `bank_me` returns that order, so the menu and "from" lists follow it).
- **How others see a customer's name** (migration `20261224220000_customer_name_display.sql`): `bank.customers.name_display` = `initial` ("First L.", default) or `full`. `bank._party_name` (payments, `bank_lookup`, history) follows it; staff consoles always show the full name. Customers choose on Cards & requests → "How others see your name" (`bank_set_name_display`; `bank_me` returns `name_display`).
- `bank_lookup` (the Send → Review step) accepts JEX's `jex` account, same as `bank_send`, so customers can pay for swaps.
- **One-click swap payment** (migration `20261217000400`): for hosted currencies `/swap/[ref]` shows "Pay with <bank> ↗", opening `{bank}/pay/<JEX ref>` in a new tab (`(customer)/pay/[ref]`). `bank_swap_bill` shows the amount, JEX's account and the reference on the locked safety screen; the customer picks an account and clicks Authorize → `bank_pay_swap` pays exactly `amount_in` to the `jex` account with the reference as the note (only the login that started the swap, only while it's awaiting payment and not expired), and the hosted-deposit trigger runs the swap at once. Connected banks get the same button when their `/info` gives `pay_url` (saved by the connection test in `bank_links.pay_url`, migration `20261218000000`; shown as the "One-click payment" check): `/swap/[ref]` opens `{pay_url}?to=<JEX account>&amount=<decimal>&reference=<ref>`. The JCB's is bank.jollaria.org/pay (locked approval screen in the consumer bank). Without `pay_url`, customers pay by hand.
- **Payout account check** (migration `20261218000000`): the swap form checks the account half a second after typing stops (`GET /swap/check-account?to&account` → `checkPayoutAccount` in `$lib/server/swaps.ts`: hosted banks via `jex_server_hosted_account`, connected banks via `GET {bank}/accounts/{number}`) and shows ✓/✗ with the reason under the field; Start swap stays disabled until it's ✓, and the start action checks again.

**Layout:** the bank shell is a fixed frame (`.bank:has(.shell)` is 100dvh; only `.main` scrolls, so the header, sidebar footer and sandbox bar stay put; the public site header is sticky). When the top-nav tabs don't fit, the extra ones move into a **More** menu (`Shell.svelte` measures an invisible copy of the tabs with a ResizeObserver).

Phase 2 (not built): business banking, notifications, custom domains per nation.

## Swaps, deposits and payouts (migration `20261215170245_swaps.sql`)

- **Flow:** `/swap` → form action `start` → `jex_swap_create` (secret + session; ref `JEX-XXXX-XXXX`, 30 min, slippage allowance 0.5/1/2%, max 3 open and 30/day per person; sandbox currencies admin-only) → `/swap/[ref]` shows "pay exactly N to JEX's account with the reference in the note". The deposit is booked `transfer_in` member_bank → escrow, `_jex_process_deposit` swaps escrow → jar → CWU → jar → escrow and makes a payout; sending it books `transfer_out`. Wrong amount, late, unknown reference, price moved or jar paused → `_jex_refund` (no sender account → held for an admin).
- **Hosted banks:** trigger on `bank.transfers` (payment to the `jex` account with a JEX reference) and payouts inside the DB at once.
- **Connected banks:** JEX polls `GET {bank}/deposits?since=` (`$lib/server/swaps.ts`) while a swap page is open (≤ every 10 s per bank), from Admin → Swaps, and by the daily Vercel cron `/api/cron/sweep` (needs env `CRON_SECRET`; Hobby = daily only). The cursor starts when the jar opened, never earlier. Payouts are `POST {bank}/transfers` with `dry_run:false` and `idempotency_key` = payout id (400/422 = final failure, else retried). `POST /api/v1/deposits` lets banks push, but Vercel Authentication blocks outside servers for now.
- **Exact match:** a statement or connection test showing LESS than the books pauses the jar (`_jex_balance_reported`); more is only flagged. Shrinking a jar moves money to the `fees` account ("set aside for JEX"), not back to the bank.
- **Admin → Swaps:** unsent payouts (retry, optionally to a new account), held deposits (return), latest swaps, "Check banks and send payouts now". Portfolio shows "Your swaps".
- **The JCB moves only whole Jollars** (DB check `transactions_amount_whole_number`), so its protocol has 0 decimals and JFJ must be added to JEX with **0 decimals**.

## Not built yet

Deal escrow, webhooks, the rest of API v2.
