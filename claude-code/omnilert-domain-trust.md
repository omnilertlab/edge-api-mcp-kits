# OmniLertLab Domain Trust API — instructions for Claude Code

Use these rules whenever the task involves verifying an email address's
deliverability or auditing a domain's trust signals (DNS, disposable
status, HTTPS).

Base URL: `https://omnilert-domain-trust-api.yazduniaca.workers.dev`
MCP server: the same base URL + `/mcp`. Tools:
`verify_email_deliverability`, `audit_domain_trust`. Prefer the MCP
tools when the MCP server is connected; otherwise call the REST
endpoints below with curl or fetch.
Free tier: 25 requests/day per IP, no key. Paid plans authenticate with
`Authorization: Bearer <Polar license key>` or `X-API-Key: <key>`.

## Email verification

Call `GET /v1/email/verify?email=<email>`.

- The score field is **`deliverabilityScore`** (0–100) — NOT `score`.
  Reading `data.score` returns undefined. This is the single most common
  bug in clients built against this API.
- The check covers syntax, role-account status, an 80-domain disposable
  list, and live MX records via DNS-over-HTTPS.
- Reference point: `test@gmail.com` scores 100. For gating, treat
  50 and above as deliverable; below 50, flag the address — do not
  silently accept it.

## Domain audit

Call `GET /v1/domain/audit?domain=<domain>`.

- Here the score field IS **`score`** (0–100) — the opposite of the
  email endpoint. Do not mix the two up.
- The audit checks live DNS (MX/TXT/CAA/A via DoH), RDAP registration
  data, and an HTTPS HEAD redirect check.
- Reference point: `google.com` scores 75. For gating, treat 50 and
  above as trusted.

## Recipes that use this API

- `recipes/supplier-onboarding.py` / `.mjs` — email + domain inside a
  six-call supplier gate.
- `recipes/customer-kyc.py` / `.mjs` — email + domain inside a
  new-customer check, gated on the AI-readiness audit.
- `recipes/competitor-ai-benchmark.py` / `.mjs` — domain audit as the
  tie-break in a three-site AI-readiness ranking.
- `recipes/prospect-domain-audit.py` / `.mjs` — email + domain per
  prospect in a batch qualification list.
