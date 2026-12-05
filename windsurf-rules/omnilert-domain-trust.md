---
trigger: model_decision
description: Use when verifying an email address's deliverability or auditing a domain's trust signals (DNS, disposable status, HTTPS) via the OmniLertLab Domain Trust API
---

# OmniLertLab Domain Trust API

Base URL: `https://omnilert-domain-trust-api.yazduniaca.workers.dev`
MCP server: same base URL + `/mcp` (tools: `verify_email_deliverability`, `audit_domain_trust`). Wire it into Cascade with [`mcp-configs/windsurf.json`](../mcp-configs/windsurf.json).
Free tier: 25 requests/day per IP, no key. Paid: `Authorization: Bearer <Polar license key>` or `X-API-Key: <key>`.

## Email verification — `GET /v1/email/verify?email=<email>`

- The response field for the score is **`deliverabilityScore`** (0–100), NOT `score`. Reading `data.score` returns undefined — this has bitten every client built so far.
- Checks syntax, role-account status, an 80-domain disposable list, and live MX records via DNS-over-HTTPS.
- Known reference: `test@gmail.com` scores 100. Treat >= 50 as deliverable for gating; below 50, flag the address, do not silently accept it.

## Domain audit — `GET /v1/domain/audit?domain=<domain>`

- The response field for the score IS **`score`** (0–100) — the opposite of the email endpoint. Do not mix the two up.
- Checks live DNS (MX/TXT/CAA/A via DoH), RDAP registration data, and an HTTPS HEAD redirect check.
- Known reference: `google.com` scores 75. Treat >= 50 as trusted for gating.

## Recipes that use this API

- `recipes/supplier-onboarding.py` / `.mjs` — email + domain as part of a six-call supplier gate.
- `recipes/customer-kyc.py` / `.mjs` — email + domain as part of a new-customer check, gated on the AI-readiness audit.
- `recipes/competitor-ai-benchmark.py` / `.mjs` — domain audit as the tie-break in a three-site AI-readiness ranking.
- `recipes/prospect-domain-audit.py` / `.mjs` — email + domain per prospect in a batch qualification list.
