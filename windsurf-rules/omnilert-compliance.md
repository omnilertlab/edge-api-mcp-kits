---
trigger: model_decision
description: Use when screening a person or company name against sanctions lists, or validating an EU VAT number or an IBAN, via the OmniLertLab Compliance API
---

# OmniLertLab Compliance API

Base URL: `https://omnilert-compliance-api.yazduniaca.workers.dev`
MCP server: same base URL + `/mcp` (tools: `screen_sanctions`, `validate_eu_vat`, `validate_iban`). Wire it into Cascade with [`mcp-configs/windsurf.json`](../mcp-configs/windsurf.json).
Free tier: 25 requests/day per IP, no key. Paid: `Authorization: Bearer <Polar license key>` or `X-API-Key: <key>`.

## Sanctions screening — `GET /v1/sanctions/screen?name=<name>&threshold=0.8`

- Screens against 25,933 live entities (19,630 OFAC SDN + 6,303 EU consolidated list) held in Cloudflare D1 and synced daily at 03:00 UTC.
- The default threshold is `0.8`; a name matches only at score >= threshold. The response returns `matchCount` plus `matches[]` with `name`, `list` (`OFAC-SDN` / `EU-FSF`) and `score`.
- A match that rests on one short (< 5 chars) or common given-name token is capped at 0.6, so it will NOT match at the default threshold — "John Smith" and bare "John" return 0 matches, while "Vladimir Putin" scores 1.0.
- Never lower the threshold to chase a single-token hit; screen the full legal name if a name must be cleared.
- Sanity-check true positives: `Vladimir Putin` (2 matches), `Saddam Hussein` (16 matches).

## EU VAT validation — `GET /v1/vat/validate?vatNumber=<vat>`

- Canonical form: `?vatNumber=IE6388047V`. Aliases also work: `?country=IE&vat=6388047V` and `?country=IE&vatNumber=6388047V`.
- Checks the official EU VIES service live (REST primary, SOAP fallback). On success the response carries the registered company name (`valid: true` — e.g. `GOOGLE IRELAND LIMITED` for `IE6388047V`).
- If VIES is unreachable the endpoint falls back to structural-only validation and says so (`viesChecked: false`) — treat that as "format OK, not verified", never as a VIES confirmation.
- The VAT failure reason is non-deterministic when VIES is slow (timeout wording vs "invalid" wording for the same number). Pin only `valid: false` in verdicts, never the reason string.
- Known invalid: `DE136695976` is not a valid VAT number per VIES.

## IBAN validation — `GET /v1/iban/validate?iban=<iban>`

- Offline mod-97 + format check, instant. The response gives `valid` plus a machine-readable failure reason (`checksum`, `length`, `format`) — IBAN reasons ARE deterministic and safe to pin in verdicts.
- Do not use the widely-copied Irish example `IE29AIBK93104712345678` as a valid IBAN — it fails mod-97 on the live endpoint.

## Recipes that use this API

- `recipes/supplier-onboarding.py` / `.mjs` — screen + VAT + IBAN as part of a six-call supplier gate.
- `recipes/batch-sanctions-screen.py` / `.mjs` — screen a whole watchlist; verdict `FAIL` by design when any name flags.
- `recipes/batch-vat-iban-validation.py` / `.mjs` — validate a list of VAT + IBAN pairs; verdict `FAIL` by design when any entry is invalid.
