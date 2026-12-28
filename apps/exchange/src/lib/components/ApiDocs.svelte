<script lang="ts">
	import { page } from '$app/state';
	/** The JEX API reference, shown on /developers and in the Resources pop-up. */
	let { toc = true }: { toc?: boolean } = $props();
	const base = $derived(`${page.url.origin}/api/v1`);
</script>

<div class="api-docs">
		{#if toc}<nav class="toc" aria-label="On this page">
			<a href="#keys">Keys</a><a href="#amounts">Amounts</a><a href="#errors">Errors</a><a href="#rates">Rates</a><a href="#quote">Quote</a><a href="#nation">Your country</a><a href="#statements">Statements</a><a href="#deposits">Deposits</a><a href="#bank-protocol">Bank protocol</a><a href="#swaps">How swaps work</a><a href="#next">Coming next</a>
		</nav>{/if}
		<p>Base URL: <code>{base}</code>. Everything is JSON over HTTPS.</p>

		<h2 id="keys">Keys</h2>
		<p>Each connected country gets API keys that starts with <code>jex_</code>. Send it in a header:</p>
		<pre>Authorization: Bearer jex_…</pre>
		<ul>
			<li>The key is shown once, when JEX creates it. JEX keeps only a fingerprint (hash) of it.</li>
			<li><b>Keep it on your bank's server.</b> Never put it in a web page, a phone app or a public setting. Anyone with the key can act for your country.</li>
			<li>Your country's representatives can create and revoke keys themselves under <b>Your country</b> (up to 5 active).</li>
		</ul>
		<p>Rates and quotes are public and need no key.</p>

		<h2 id="amounts">Amounts</h2>
		<p>Amounts are <b>text</b>, written in whole units with the currency's decimal places, like <code>"1250.50"</code>, so nothing is lost to rounding. Inside <code>jar</code> and <code>jex_account</code> they are in the smallest unit (cents, or millionths of a CWU). Rates and prices are plain numbers and are only for showing people.</p>

		<h2 id="errors">Errors</h2>
		<pre>{`{ "error": { "code": "invalid_key", "message": "The API key is missing, wrong or revoked." } }`}</pre>
		<div class="scroll">
			<table>
				<thead><tr><th>Status</th><th>Code</th><th>Meaning</th></tr></thead>
				<tbody>
					<tr><td>400</td><td><code>bad_request</code></td><td>Something in the request is wrong. The message says what.</td></tr>
					<tr><td>401</td><td><code>invalid_key</code></td><td>The key is missing, wrong or revoked.</td></tr>
					<tr><td>404</td><td><code>unknown_currency</code></td><td>No jar for that currency.</td></tr>
					<tr><td>409</td><td><code>jar_paused</code>, <code>suspended</code>, <code>no_liquidity</code></td><td>The swap can't happen right now.</td></tr>
					<tr><td>429</td><td><code>rate_limited</code></td><td>Too many requests (statements: 60 an hour).</td></tr>
					<tr><td>503</td><td><code>unavailable</code></td><td>The exchange can't be reached. Try again later.</td></tr>
				</tbody>
			</table>
		</div>

		<h2 id="rates"><span class="verb">GET</span> /rates</h2>
		<p>Every jar and the exchange rates between open currencies. Cached for 15 seconds.</p>
		<pre>{`{
  "generated_at": "2026-12-12T21:00:00Z",
  "currencies": [
    { "code": "AUR", "name": "Aurel", "symbol": "Au", "decimals": 2,
      "nation": { "code": "XA", "name": "Aurelia", "tier": "member" },
      "status": "active", "fee_bps": 30, "price_in_cwu": 0.1,
      "jar": { "currency": "500000.00", "cwu": "50000.000000",
               "paid_in_cwu": "0.000000", "trading_limit_cwu": "100000.000000" },
      "opened_at": "…" }
  ],
  "rates": { "AUR": { "BOR": 4 }, "BOR": { "AUR": 0.25 } }
}`}</pre>
		<p><code>rates[A][B]</code> is how many units of B one unit of A buys at the middle price, before fees.</p>

		<h2 id="quote"><span class="verb">GET</span> /quote?from=AUR&amp;to=BOR&amp;amount=100</h2>
		<p>What swapping <code>amount</code> of <code>from</code> into <code>to</code> would pay right now. The swap goes through each jar's CWU and pays each jar's fee.</p>
		<pre>{`{
  "from": "AUR", "to": "BOR",
  "amount_in": "100.00", "amount_out": "398",
  "rate": 3.98, "mid_rate": 4, "price_impact": 0.005,
  "fees_bps": { "AUR": 30, "BOR": 30 },
  "via_cwu": "9.968014",
  "capped": false,
  "within_trading_limit": true,
  "note": "A quote, not a promise: prices move with every trade."
}`}</pre>
		<ul>
			<li><code>amount_in</code> can be a little less than you asked: it is the least that buys the same whole-unit payout, so nothing is left behind in the jar.</li>
			<li><code>capped</code>: a jar only pays out CWU that buyers paid in plus a quarter of its starting CWU, so a big sale may be cut down. <code>amount_in</code> then shows what would really be sold. A swap is only made when the whole amount fits.</li>
			<li><code>within_trading_limit</code>: false if the swap would push the <code>to</code> country past its trading limit. Such a swap would be refused. Always true for Trusted countries, which have no limit.</li>
		</ul>

		<h2 id="nation"><span class="verb">GET</span> /nation <span class="pill">Key</span></h2>
		<p>Your country's profile, its jar, and JEX's account at your central bank. <code>trading_limit_cwu</code> is <code>null</code> for Trusted countries: they have no trading limit.</p>
		<pre>{`{
  "code": "JL", "name": "…", "membership": "connected", "tier": "member",
  "trading_limit_cwu": "100000.000000",
  "currency": { "code": "JLR", "name": "…", "symbol": "…", "decimals": 2 },
  "jar": { "status": "active", "fee_bps": 30, "currency_reserve": "50000000",
           "cwu_reserve": "…", "starting_cwu": "…", "paid_in_cwu": "…", "opened_at": "…" },
  "jex_account": {
    "expected_balance": "50000000",
    "last_statement": { "reported_balance": "50000000", "expected_balance": "50000000",
                        "matches": true, "as_of": "…", "received_at": "…" }
  }
}`}</pre>

		<h2 id="statements"><span class="verb">POST</span> /statements <span class="pill">Key</span></h2>
		<p>Tell JEX what its account at your central bank holds. JEX checks it against its own records. Send one at least once a day, and after any change.</p>
		<pre>{`{ "balance": "500000.00", "as_of": "2026-12-12T21:00:00Z", "note": "end of day" }`}</pre>
		<p><code>as_of</code> (within the last 30 days) and <code>note</code> (up to 500 characters) are optional. The answer, with status 201:</p>
		<pre>{`{ "currency": "JLR", "decimals": 2,
  "reported_balance": "50000000", "expected_balance": "50000000",
  "difference": "0", "matches": true }`}</pre>
		<p>The account must hold <b>exactly</b> what JEX's books say. If it holds <b>less</b>, the country's jar is paused at once while it's looked into. More is only flagged (usually a payment JEX hasn't picked up yet). Under the Charter, a member that freezes, seizes or taxes JEX's account is suspended at once.</p>

		<h2 id="deposits"><span class="verb">POST</span> /deposits <span class="pill">Key</span></h2>
		<p>Optional: tell JEX straight away that someone paid into JEX's account at your bank. JEX also asks your bank itself (<code>GET /deposits</code> below), so this only makes swaps faster.</p>
		<pre>{`{ "id": "TX-8C8F5614EB", "amount": "100.00", "from_account": "…",
  "reference": "Swap JEX-7KQ2-91AD", "received_at": "2026-12-15T16:31:22Z" }`}</pre>
		<p><code>id</code> is your bank's own transaction id; sending the same one twice is harmless. Payments without a JEX reference (<code>JEX-XXXX-XXXX</code>) are ignored. The answer is <code>{`{ "ignored": false, "duplicate": false, "status": "swapped", "note": null }`}</code>.</p>

		<h2>Try it</h2>
		<pre>{`curl ${base}/rates
curl -H "Authorization: Bearer $JEX_API_KEY" ${base}/nation
curl -X POST -H "Authorization: Bearer $JEX_API_KEY" -H "Content-Type: application/json" \\
     -d '{"balance":"500000.00"}' ${base}/statements`}</pre>

		<h2 id="bank-protocol">Bank protocol (jex-bank/2)</h2>
		<p>The API above is how your bank calls JEX. The bank protocol is the other direction: how <b>JEX calls your bank</b>. Every connected central bank serves the same five endpoints, so JEX can work with any of them the same way. A currency can only be listed once its bank passes the connection test with version 2.</p>
		<ol>
			<li>Your bank opens an account for JEX and creates an <b>access key</b> for JEX. It lets JEX read that account, list payments into it, check account numbers and pay out of it (only out of JEX's own account).</li>
			<li>Your representative enters the bank's JEX address and the key under <b>Your country → Central bank connection</b> and presses <b>Save and test</b>.</li>
			<li>JEX's server calls the endpoints. When every check passes, the bank shows as connected and the balance JEX sees is recorded as a statement. The test must have passed in the last 24 hours when the jar opens, and JEX's account must hold exactly what goes into it.</li>
		</ol>
		<p>JEX sends <code>Authorization: Bearer &lt;access key&gt;</code> on every call. Amounts are decimal text with the currency's decimal places, like <code>"1000000.00"</code>. The address must be <code>https://</code> on a public domain; JEX does not follow redirects and waits at most 8 seconds.</p>
		<div class="scroll">
			<table>
				<thead><tr><th>Call</th><th>Answer</th></tr></thead>
				<tbody>
					<tr><td><code>GET /info</code></td><td><code>{`{ "protocol": "jex-bank/2", "bank_name": "…", "currency": { "code": "JFJ", "decimals": 2 }, "jex_account_number": "…" }`}</code><br />The currency code and decimal places must match the country's currency on JEX. Optional <code>"pay_url"</code> (https): a page where a customer approves a swap payment in one click. JEX opens <code>{"{pay_url}?to=<JEX account>&amount=<decimal>&reference=<JEX ref>"}</code> in a new tab; the bank must only let it pay JEX's own account, once per reference.</td></tr>
					<tr><td><code>GET /jex-account</code></td><td><code>{`{ "number": "…", "balance": "1000000.00", "currency": "JFJ", "as_of": "2026-12-12T12:00:00Z", "open": true, "frozen": false }`}</code></td></tr>
					<tr><td><code>GET /accounts/{'{number}'}</code></td><td><code>{`{ "exists": true, "can_receive": true }`}</code> Never names.</td></tr>
					<tr><td><code>POST /transfers</code></td><td>Dry run: <code>{`{ "to_account": "…", "amount": "10.00", "reference": "…", "dry_run": true }`}</code> → <code>{`{ "dry_run": true, "would_succeed": true, "reason": null }`}</code>. Nothing moves.<br />Payout: <code>{`{ "to_account": "…", "amount": "10.00", "reference": "JEX swap JEX-7KQ2-91AD", "idempotency_key": "…", "dry_run": false }`}</code> → <code>{`{ "id": "…", "status": "completed" }`}</code>. Pays from JEX's account only. The same <code>idempotency_key</code> must never pay twice: answer it with the first result. Refuse with status 422 and an error code when it can't be paid.</td></tr>
					<tr><td><code>GET /deposits?since=…</code></td><td><code>{`{ "deposits": [{ "id": "…", "amount": "100.00", "from_account": "…", "reference": "the payment note", "received_at": "…" }] }`}</code> Payments into JEX's account since that time, oldest first.</td></tr>
				</tbody>
			</table>
		</div>
		<p>Errors: any status other than 200 with <code>{`{ "error": { "code": "…", "message": "…" } }`}</code>. The Jollar Central Bank serves this protocol at <code>https://jcb.jollaria.org/jex/v1</code>.</p>

		<h2 id="swaps">How swaps work</h2>
		<ol>
			<li>A person starts a swap on JEX (say 100 AUR to BOR) and gives their account at the Borealis bank. JEX checks that account with the bank, locks the price for 30 minutes and gives a reference like <code>JEX-7KQ2-91AD</code>.</li>
			<li>They pay exactly 100 AUR into JEX's account at the Aurelia bank, with the reference in the payment note.</li>
			<li>JEX sees the payment (pushed to <code>POST /deposits</code>, or read from <code>GET /deposits</code>), swaps through both jars and pays the BOR out with <code>POST /transfers</code>.</li>
			<li>Wrong amount, late, unknown reference, or the price moved more than the person allowed: the money goes back to the account it came from.</li>
		</ol>
		<p>Payments into JEX's account without a JEX reference (a country funding its jar, for example) are not treated as swaps.</p>

		<h2 id="next">Coming next</h2>
		<p>Transfers between members, deals, and notifications when something changes. To get a key, your country must be a member: <a href="/join">see how to join</a>.</p>
</div>

<style>
	.api-docs :global(p code),
	.api-docs :global(li code),
	.api-docs :global(h2) {
		overflow-wrap: anywhere;
	}
	pre {
		background: var(--panel);
		border: 1px solid var(--line);
		border-radius: 10px;
		padding: 14px 16px;
		overflow-x: auto;
		font-size: 13px;
		line-height: 1.5;
	}
	h2 {
		margin-top: 36px;
	}
	.verb {
		font-size: 0.7em;
		background: var(--acc);
		color: #fff;
		border-radius: 6px;
		padding: 2px 8px;
		vertical-align: middle;
	}
	.toc {
		display: flex;
		flex-wrap: wrap;
		gap: 8px;
		margin: 16px 0;
	}
	.toc a {
		padding: 5px 12px;
		border: 1px solid var(--line);
		border-radius: 999px;
		text-decoration: none;
		color: var(--ink);
		font-size: 14px;
	}
</style>
