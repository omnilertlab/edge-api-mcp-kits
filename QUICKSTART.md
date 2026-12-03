# Quickstart — OmniLertLab Edge APIs

Three live APIs, each also a Remote MCP Server. Free tier on every
product: **25 requests/day per IP, no key, no card.** Paid plans
authenticate with `Authorization: Bearer <api_key>`.

| Product | What it does | Live base URL |
|---|---|---|
| Compliance API | Sanctions screening (OFAC/EU), EU VAT, IBAN | https://omnilert-compliance-api.yazduniaca.workers.dev |
| Domain Trust API | Email deliverability, domain trust audit | https://omnilert-domain-trust-api.yazduniaca.workers.dev |
| Web Markdown API | Webpage → Markdown, AI-readiness audit | https://omnilert-web-markdown-api.yazduniaca.workers.dev |

## 1. Try it with curl (60 seconds, no key)

```bash
curl "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/sanctions/screen?name=Vladimir%20Putin"
curl "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/vat/validate?vatNumber=IE6388047V"
curl "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/iban/validate?iban=GB29NWBK60161331926819"
curl "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/email/verify?email=hello@example.com"
curl "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/domain/audit?domain=example.com"
curl "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/markdown?url=https://example.com"
curl "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/ai-audit?url=https://example.com"
```

Every response is one JSON envelope:
`{"ok": true, "data": {...}, "meta": {...}}`.
Errors use clean HTTP codes: `400` bad input, `402` quota/plan limit,
`429` free-tier quota exhausted (the body includes upgrade links).

Verified live 2026-12-03: sanctions screen returns 2 matches over
25,933 entities; VAT `IE6388047V` valid (`GOOGLE IRELAND LIMITED`);
IBAN valid; email score 45; domain score 75; Markdown 25 words;
AI-readiness score 0. Full outputs are in each product's
`examples/sample-response.json`.

## 2. Use it from your AI client (MCP)

One copy-paste wires all three servers into Claude Desktop, Cursor or
Windsurf — [`mcp-configs/claude-desktop.json`](mcp-configs/claude-desktop.json),
[`mcp-configs/cursor.json`](mcp-configs/cursor.json),
[`mcp-configs/windsurf.json`](mcp-configs/windsurf.json).
Replace `YOUR_POLAR_API_KEY` with your Polar license key, or delete the
`Authorization` header to use the free tier.

Want just one API? Each product folder has single-server configs in its
own `mcp-configs/` folder (same three clients). MCP tools:

- Compliance: `screen_sanctions`, `validate_eu_vat`, `validate_iban`
- Domain Trust: `verify_email_deliverability`, `audit_domain_trust`
- Web Markdown: `webpage_to_markdown`, `audit_ai_readiness`

## 3. Use it from code

Each product folder has dependency-free Python + Node quickstarts with
real sample responses:

```bash
python3 compliance-api/examples/python-quickstart.py
node    compliance-api/examples/node-quickstart.mjs
python3 domain-trust-api/examples/python-quickstart.py
node    domain-trust-api/examples/node-quickstart.mjs
python3 web-markdown-api/examples/python-quickstart.py
node    web-markdown-api/examples/node-quickstart.mjs
```

Set `OMNILERT_API_KEY` for a paid plan.

## 4. Use it from n8n / Make

Each product folder has an importable starter workflow
(`n8n-workflow.json`, `make-workflow.json`): Webhook → the product's
endpoints → response. Import in n8n via Workflows → Import from File;
no credentials needed on the free tier.

Need all three APIs in one flow? See
[`recipes/supplier-onboarding-n8n.json`](recipes/supplier-onboarding-n8n.json)
(supplier onboarding: sanctions + VAT + IBAN + email + domain + Markdown,
one `PASS`/`FAIL` verdict), or the Python/Node versions in
[`recipes/`](recipes/).

## 5. Pricing & subscribing

| Product | Pro | Ultra | Mega |
|---|---|---|---|
| Compliance API | $15/mo — 10,000 req/mo | $49/mo — 50,000 req/mo | $99/mo — 150,000 req/mo |
| Domain Trust API | $12/mo — 10,000 req/mo | $39/mo — 50,000 req/mo | $89/mo — 150,000 req/mo |
| Web Markdown API | $12/mo — 10,000 req/mo | $39/mo — 50,000 req/mo | $89/mo — 150,000 req/mo |

- Polar.sh checkouts — Compliance: [Pro $15/mo](https://buy.polar.sh/polar_cl_z9rhda5CbPUa3TetdL9pmEStApV6xROhK83ra01dlix) ·
  [Ultra $49/mo](https://buy.polar.sh/polar_cl_mPnL1vS4kx61wiyzcVSeqNhDK2Nqr5Agbcu8b0qPzwG) ·
  [Mega $99/mo](https://buy.polar.sh/polar_cl_I5Z64yEyrAaHfdMC9LKn55pbKTpnz2wSlp0HE221Xil) ·
  Domain Trust: [Pro $12/mo](https://buy.polar.sh/polar_cl_18YICLvFkP5mSiq7mbqB8l0eqGEhWuCdUYmcO296Ewm) ·
  [Ultra $39/mo](https://buy.polar.sh/polar_cl_RIuQSEmqjOPGrsqKUT5MfDVgcHxnfwsGTwQgu2lZBNB) ·
  [Mega $89/mo](https://buy.polar.sh/polar_cl_GvMhJF2eRTWK8t9tCv7ICJ1jzLtLUN98VuCrX1Ck1j5) ·
  Web Markdown: [Pro $12/mo](https://buy.polar.sh/polar_cl_5QE1eSEIoKXsTyldf5RsOvNNLwyQviB1E5PNc3uazWg) ·
  [Ultra $39/mo](https://buy.polar.sh/polar_cl_W7bopShIqZnEGy9xRME68FLqRmbgw9uWeLhOz0LTn6I) ·
  [Mega $89/mo](https://buy.polar.sh/polar_cl_HHFKCXvuMyTOmIxieClRTBrCvZmSrQ8yfZtvx2azvJ6)
- RapidAPI Hub: [Compliance](https://rapidapi.com/omnilertlab/api/omnilertlab-compliance) ·
  [Domain Trust](https://rapidapi.com/omnilertlab/api/omnilertlab-domain-trust) ·
  [Web Markdown](https://rapidapi.com/omnilertlab/api/omnilertlab-web-markdown)

Machine-readable specs: each Worker serves OpenAPI 3.1 at
`/openapi.json` (e.g. https://omnilert-compliance-api.yazduniaca.workers.dev/openapi.json).
MCP Registry: `io.github.omnilertlab/compliance-api`,
`io.github.omnilertlab/domain-trust-api`,
`io.github.omnilertlab/web-markdown-api`.
