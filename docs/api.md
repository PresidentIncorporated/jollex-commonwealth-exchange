# JEX API v1

The JEX API connects member countries' central banks to the Jollex Commonwealth Exchange.
Base URL: `https://jex.jollaria.org/api/v1`. Everything is JSON over HTTPS.

## Keys

JEX gives each connected country an API key (`jex_` + 64 hex characters). Send it as:

```
Authorization: Bearer jex_…
```

- The key is shown once, when JEX creates it. JEX stores only a hash of it.
- Keep it on your server. Never put it in a web page, an app, or a `VITE_*`/public variable.
- A key can be revoked at any time. Ask JEX for a new one if it leaks.

`/rates` and `/quote` are public and need no key.

## Amounts

Amounts are **strings** in whole units with the currency's decimal places (`"1250.50"`), so nothing is lost to floating point. Rates and prices are numbers and are for display only.

## Errors

Errors use HTTP status codes and a body like:

```json
{ "error": { "code": "invalid_key", "message": "The API key is missing, wrong or revoked." } }
```

| Status | code | Meaning |
| --- | --- | --- |
| 400 | `bad_request` | Something in the request is wrong; the message says what. |
| 401 | `invalid_key` | Missing, wrong or revoked key. |
| 404 | `unknown_currency` | No jar for that currency. |
| 409 | `jar_paused`, `suspended`, `no_liquidity` | The swap can't happen right now. |
| 429 | `rate_limited` | Too many requests (statements: 60 an hour). |
| 503 | `unavailable` | The exchange database can't be reached. Try again later. |

## Endpoints

### `GET /rates`

Every jar and the exchange rates between open currencies. Cached for 15 seconds.

```json
{
  "generated_at": "2026-12-12T21:00:00Z",
  "currencies": [
    { "code": "AUR", "name": "Aurel", "symbol": "Au", "decimals": 2,
      "nation": { "code": "XA", "name": "Aurelia", "tier": "member" },
      "status": "active", "fee_bps": 30, "price_in_cwu": 0.1,
      "jar": { "currency": "500000.00", "cwu": "50000.000000", "paid_in_cwu": "0.000000", "trading_limit_cwu": "100000.000000" },
      "opened_at": "…" }
  ],
  "rates": { "AUR": { "BOR": 4 }, "BOR": { "AUR": 0.25 } }
}
```

`rates[A][B]` is how many units of B one unit of A buys at mid prices, before fees.

### `GET /quote?from=AUR&to=BOR&amount=100`

What swapping `amount` of `from` into `to` would pay right now. The swap goes through each jar's CWU and pays each jar's fee.

```json
{
  "from": "AUR", "to": "BOR",
  "amount_in": "100.00", "amount_out": "398",
  "rate": 3.98, "mid_rate": 4, "price_impact": 0.005,
  "fees_bps": { "AUR": 30, "BOR": 30 },
  "via_cwu": "9.968014",
  "capped": false,
  "within_trading_limit": true,
  "note": "A quote, not a promise: prices move with every trade."
}
```

- `capped`: a jar only pays out CWU that buyers paid in, so a large sale may be cut down. `amount_in` then shows what would actually be sold.
- `within_trading_limit`: false if the swap would push the `to` country past its trading limit. Such a swap would be refused.

### `GET /nation` (key)

Your country's profile, its jar, and JEX's account at your central bank.

```json
{
  "code": "JL", "name": "…", "membership": "connected", "tier": "member",
  "trading_limit_cwu": "100000.000000",
  "currency": { "code": "JLR", "name": "…", "symbol": "Ɉ", "decimals": 2 },
  "jar": { "status": "active", "fee_bps": 30, "currency_reserve": "50000000", "cwu_reserve": "…", "starting_cwu": "…", "paid_in_cwu": "…", "opened_at": "…" },
  "jex_account": {
    "expected_balance": "50000000",
    "last_statement": { "reported_balance": "50000000", "expected_balance": "50000000", "matches": true, "as_of": "…", "received_at": "…" }
  }
}
```

Amounts inside `jar` and `jex_account` are in **minor units** (cents, or micro-CWU for CWU), as strings.

### `POST /statements` (key)

Report what JEX's account at your central bank holds. JEX compares it with its own ledger. Send one at least daily, and after any change.

Request:

```json
{ "balance": "500000.00", "as_of": "2026-12-12T21:00:00Z", "note": "end of day" }
```

`as_of` (optional, within the last 30 days) and `note` (optional, up to 500 characters).

Response `201`:

```json
{ "currency": "JLR", "decimals": 2, "reported_balance": "50000000", "expected_balance": "50000000", "difference": "0", "matches": true }
```

A difference that isn't explained is investigated. Under the Charter, a member that freezes, seizes or taxes JEX's account is suspended at once.

## Example

```bash
curl https://jex.jollaria.org/api/v1/rates
curl -H "Authorization: Bearer $JEX_API_KEY" https://jex.jollaria.org/api/v1/nation
curl -X POST -H "Authorization: Bearer $JEX_API_KEY" -H "Content-Type: application/json" \
     -d '{"balance":"500000.00"}' https://jex.jollaria.org/api/v1/statements
```

## Coming in v2

Swaps for citizens, transfers between members, deals, and webhooks.
