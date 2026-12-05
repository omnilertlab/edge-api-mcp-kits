# OmniLertLab Compliance API — instructions for Claude Code

Use these rules whenever the task involves screening a name against
sanctions lists, validating an EU VAT number, or validating an IBAN.

Base URL: `https://omnilert-compliance-api.yazduniaca.workers.dev`
MCP server: the same base URL + `/mcp`. Tools: `screen_sanctions`,
`validate_eu_vat`, `validate_iban`. Prefer the MCP tools when the MCP
server is connected; otherwise call the REST endpoints below with curl
or fetch.
Free tier: 25 requests/day per IP, no key. Paid plans authenticate with
`Authorization: Bearer <Polar license key>` or `X-API-Key: <key>`.

## Sanctions screening

Call `GET /v1/sanctions/screen?name=<name>&threshold=0.8`.

- The live list holds 25,933 entities (19,630 OFAC SDN + 6,303 EU
  consolidated list), stored in Cloudflare D1 and re-synced daily at
  03:00 UTC.
- Keep the threshold at `0.8`. A name only matches when its score is at
  or above the threshold. The response gives `matchCount` and a
  `matches[]` array; each match carries `name`, `list`
  (`OFAC-SDN` or `EU-FSF`) and `score`.
- One short (< 5 characters) or common given-name token on its own is
  capped at 0.6, so it can never match at the default threshold. "John
  Smith" and a bare "John" both return zero matches — that is correct
  behaviour, not a miss. Never drop the threshold to chase a single-token
  hit; screen the full legal name instead.
- Sanity-check a new client with `Vladimir Putin` (expect 2 matches) and
  `Saddam Hussein` (expect 16 matches).

## EU VAT validation

Call `GET /v1/vat/validate?vatNumber=<vat>`.

- Use the canonical query form, e.g. `?vatNumber=IE6388047V`. The
  aliases `?country=IE&vat=6388047V` and
  `?country=IE&vatNumber=6388047V` also work.
- The endpoint checks the official EU VIES service live (REST first,
  SOAP as fallback). A successful check returns `valid: true` and the
  registered company name — `IE6388047V` resolves to
  `GOOGLE IRELAND LIMITED`.
- When VIES cannot be reached, the endpoint falls back to structural-only
  validation and reports `viesChecked: false`. Treat that as "format OK,
  not verified" — never present it as a VIES confirmation.
- The failure reason is non-deterministic when VIES is slow: the same
  number can come back with timeout wording or with "invalid" wording.
  In verdicts, pin only `valid: false`, never the reason string.
- Known invalid number: `DE136695976` is not valid per VIES.

## IBAN validation

Call `GET /v1/iban/validate?iban=<iban>`.

- This is an offline mod-97 + format check, so it answers instantly.
  The response carries `valid` and a machine-readable failure reason —
  `checksum`, `length` or `format`. Unlike VAT, IBAN reasons are
  deterministic and safe to pin in verdicts.
- Never use the widely copied Irish example `IE29AIBK93104712345678`
  as a valid IBAN: it fails mod-97 on the live endpoint.

## Recipes that use this API

- `recipes/supplier-onboarding.py` / `.mjs` — screen + VAT + IBAN inside
  a six-call supplier gate.
- `recipes/batch-sanctions-screen.py` / `.mjs` — screen a whole
  watchlist; the verdict is `FAIL` by design when any name flags.
- `recipes/batch-vat-iban-validation.py` / `.mjs` — validate a list of
  VAT + IBAN pairs; the verdict is `FAIL` by design when any entry is
  invalid.
