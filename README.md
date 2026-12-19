<div align="center"><img src="assets/logo.svg" alt="Edge API MCP Kits logo" width="120" height="120" /><h1>Edge API MCP Kits</h1><p><strong>MCP configs, n8n / Make templates and SDK quickstarts for OmniLertLab Edge APIs — live on Cloudflare Workers.</strong></p><p><a href="LICENSE"><img src="https://img.shields.io/badge/Licence-MIT-8B5CF6.svg" alt="Licence: MIT" /></a> <a href="https://workers.cloudflare.com/"><img src="https://img.shields.io/badge/Cloudflare-Workers-14B8A6.svg" alt="Cloudflare Workers" /></a> <a href="#pricing"><img src="https://img.shields.io/badge/Free-25_requests%2Fday-0B0D12.svg" alt="Free tier: 25 requests per day" /></a></p><p><a href="https://api.omnilert.tech">api.omnilert.tech</a> · <a href="rapidapi/">RapidAPI kits</a> · <a href="#pricing">Pricing</a> · <a href="SECURITY.md">Security</a></p></div>

![Compliance API logo](compliance-api/logo.svg) ![Domain Trust API logo](domain-trust-api/logo.svg) ![Web Markdown API logo](web-markdown-api/logo.svg)

[![M8ven Score](https://m8ven.ai/badge/mcp/omnilertlab/edge-api-mcp-kits?variant=verified)](https://m8ven.ai/mcp/omnilertlab/edge-api-mcp-kits?s=readme)

[![OmniLertLab Compliance — Serverdex Report Card A](https://serverdex.io/server/io-github-omnilertlab-compliance-api/report-badge.svg)](https://serverdex.io/server/io-github-omnilertlab-compliance-api?utm_source=report-badge)
[![OmniLertLab Domain Trust — Serverdex Report Card A](https://serverdex.io/server/io-github-omnilertlab-domain-trust-api/report-badge.svg)](https://serverdex.io/server/io-github-omnilertlab-domain-trust-api?utm_source=report-badge)
[![OmniLertLab Web Markdown — Serverdex Report Card A](https://serverdex.io/server/io-github-omnilertlab-web-markdown-api/report-badge.svg)](https://serverdex.io/server/io-github-omnilertlab-web-markdown-api?utm_source=report-badge)

Copy-paste MCP configs, n8n / Make workflow templates and SDK quickstarts for
OmniLertLab's three live Edge APIs, each also exposed as a Remote MCP Server.
All three run on Cloudflare Workers (Free Plan) and are free to try:
**25 requests/day per IP, no key needed.**

| Product | REST base URL | MCP URL |
|---|---|---|
| Compliance API — sanctions, EU VAT, IBAN | https://omnilert-compliance-api.yazduniaca.workers.dev | https://omnilert-compliance-api.yazduniaca.workers.dev/mcp |
| Domain Trust API — email & domain deliverability | https://omnilert-domain-trust-api.yazduniaca.workers.dev | https://omnilert-domain-trust-api.yazduniaca.workers.dev/mcp |
| Web Markdown API — webpage-to-Markdown & AI-readiness | https://omnilert-web-markdown-api.yazduniaca.workers.dev | https://omnilert-web-markdown-api.yazduniaca.workers.dev/mcp |

## Articles & RapidAPI developer kits

New here? Start with the two published walkthroughs, then grab the
copy-paste developer kits:

- 📝 **[Auditing Shopify and WooCommerce Purchase Flows for EAA / BFSG
  Anlage 3](articles/auditing-shopify-woocommerce-purchase-flows-eaa-bfsg-anlage-3.md)**
  — why the purchase flow (product page → cart → checkout → confirmation),
  not just the homepage, is where an accessibility barrier costs a
  transaction under the EAA and Germany's BFSG.
- 📝 **[RAG Ingestion and Pre-Send Email Checks on RapidAPI: Two Small
  APIs, One Pipeline Pattern](articles/rag-ingestion-and-pre-send-email-checks-rapidapi.md)**
  — feed a RAG pipeline clean Markdown with the Web Markdown API and gate
  outbound email with the Domain Trust API before you send.
- 🧰 **[RapidAPI developer kits](rapidapi/)** — subscribe-and-call kits
  for both RapidAPI listings: the
  [Web Markdown RAG guide](rapidapi/web-markdown-rag-guide.md), the
  [Domain Trust pre-send gate](rapidapi/domain-trust-guide.md),
  TypeScript/Python examples in [`rapidapi/examples/`](rapidapi/examples/),
  and importable n8n workflows
  ([Web Markdown RAG](rapidapi/n8n-web-markdown-rag.json),
  [Domain Trust gate](rapidapi/n8n-domain-trust-gate.json)).

## Quickstart

```bash
# No key needed on the free tier (25 req/day per IP)
curl "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/iban/validate?iban=GB29NWBK60161331926819"
curl "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/email/verify?email=hello@example.com"
curl "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/markdown?url=https://example.com"
```

Every response is a consistent JSON envelope:

```json
{"ok": true, "data": {...}, "meta": {"latencyMs": 124, "sourceUpdatedAt": "2026-11-30", "requestId": "..."}}
```

Errors use clean HTTP status codes: `400` bad input, `401` bad proxy secret,
`402` payment required, `429` free-tier quota exhausted (the 429 body includes
upgrade links).

## Products

- [`compliance-api/`](compliance-api/) — Screen names against OFAC SDN / EU
  sanctions lists, validate EU VAT numbers via official VIES, validate IBANs
  (ISO 13616 mod-97). MCP tools: `screen_sanctions`, `validate_eu_vat`,
  `validate_iban`.
- [`domain-trust-api/`](domain-trust-api/) — Verify email deliverability
  (syntax, role account, disposable domain, live MX / SPF) and audit domain
  trust (SPF, DMARC, DKIM, MX, CAA, DNS, RDAP age, HTTPS) with 0–100 scores.
  MCP tools: `verify_email_deliverability`, `audit_domain_trust`.
- [`web-markdown-api/`](web-markdown-api/) — Convert any public webpage to
  clean Markdown and audit AI-readiness (llms.txt, robots.txt AI rules,
  JSON-LD, Open Graph, Schema.org) with a 0–100 score. MCP tools:
  `webpage_to_markdown`, `audit_ai_readiness`.

Each product folder has its own README, MCP configs for Claude Desktop /
Cursor / Windsurf, n8n and Make workflow templates, and Python + Node
quickstarts with real sample responses.

## Recipes — all three APIs in one flow

[`recipes/`](recipes/) chains the three products into real workflows.
First recipe: **supplier onboarding** — screen the contact against
sanctions, validate VAT + IBAN, verify the email, audit the domain, fetch
the homepage as Markdown, one `PASS`/`FAIL` verdict. Python + Node,
no dependencies, free tier, no key:

```bash
python3 recipes/supplier-onboarding.py
node recipes/supplier-onboarding.mjs
```

Same chain as an importable n8n workflow:
[`recipes/supplier-onboarding-n8n.json`](recipes/supplier-onboarding-n8n.json)
— POST to its webhook with the supplier fields, get the `PASS`/`FAIL`
verdict back as JSON. Verified live by
`scripts/verify-n8n-workflows.sh` (runs the workflow's own Verdict code
against the six live API responses; must match `sample-output.json`).

Same chain as an importable Make scenario:
[`recipes/supplier-onboarding-make.json`](recipes/supplier-onboarding-make.json)
— Custom Webhook → six HTTP modules → Set Variables verdict (same
PASS/FAIL rules, 50/50 thresholds). Verified live by
`scripts/verify-make-workflows.sh` (evaluates the scenario's own Verdict
formulas against the six live API responses; must match
`sample-output.json`).

Second recipe: **customer KYC** — screen the contact against sanctions,
verify the email, audit the domain, fetch the website as Markdown and
audit its AI-readiness, one `PASS`/`FAIL` verdict. Python + Node, same
free tier:

```bash
python3 recipes/customer-kyc.py
node recipes/customer-kyc.mjs
```

Same chain as an importable n8n workflow
([`recipes/customer-kyc-n8n.json`](recipes/customer-kyc-n8n.json)) and
Make scenario
([`recipes/customer-kyc-make.json`](recipes/customer-kyc-make.json)) —
five calls, 50/50/50 score thresholds, demo customer Cloudflare, Inc.
(verdict `PASS`, email 85, domain 75, AI-readiness 100).

Third recipe: **competitor AI-readiness benchmark** — rank three rival
homepages (Cloudflare, Akamai, Fastly) by AI-readiness score, domain
trust as the tie-break, in nine live calls. Python + Node, same free
tier:

```bash
python3 recipes/competitor-ai-benchmark.py
node recipes/competitor-ai-benchmark.mjs
```

Same chain as an importable n8n workflow
([`recipes/competitor-ai-benchmark-n8n.json`](recipes/competitor-ai-benchmark-n8n.json))
and Make scenario
([`recipes/competitor-ai-benchmark-make.json`](recipes/competitor-ai-benchmark-make.json)) —
leader Fastly (AI 100, domain 90), then Cloudflare (AI 100, domain 75),
then Akamai (AI 70, domain 80; no llms.txt).

Fourth recipe: **prospect domain audit** — qualify a list of three
prospect domains (Stripe, Shopify, Zoom) in twelve live calls: verify
the outreach email, audit the domain, audit AI-readiness, fetch the
homepage as Markdown, one `qualified` flag per prospect at 50/50/50
thresholds plus a ranking with a leader. Python + Node, same free
tier:

```bash
python3 recipes/prospect-domain-audit.py
node recipes/prospect-domain-audit.mjs
```

Same chain as an importable n8n workflow
([`recipes/prospect-domain-audit-n8n.json`](recipes/prospect-domain-audit-n8n.json))
and Make scenario
([`recipes/prospect-domain-audit-make.json`](recipes/prospect-domain-audit-make.json)) —
leader Stripe (email 85, domain 90, AI 100), then Shopify (85/90/80;
no JSON-LD), then Zoom (85/90/70; no llms.txt); all three qualify,
verdict `PASS`.

Fifth recipe: **batch sanctions screening** — screen a watchlist of
five names (Vladimir Putin, Saddam Hussein, Sundar Pichai, Satya
Nadella, Ada Lovelace) against OFAC SDN / EU sanctions in five live
calls (Compliance only), one `CLEAR`/`FLAG` status per name plus the
top match. Python + Node, same free tier:

```bash
python3 recipes/batch-sanctions-screen.py
node recipes/batch-sanctions-screen.mjs
```

Same chain as an importable n8n workflow
([`recipes/batch-sanctions-screen-n8n.json`](recipes/batch-sanctions-screen-n8n.json))
and Make scenario
([`recipes/batch-sanctions-screen-make.json`](recipes/batch-sanctions-screen-make.json)) —
Putin 2 matches, Hussein 16 matches, the other three 0; flagged 2,
cleared 3, verdict `FAIL` — the first recipe whose demo verdict is
`FAIL`, by design. See [`recipes/README.md`](recipes/README.md) for the
full recipe docs.

Sixth recipe: **batch VAT/IBAN validation** — validate a list of five
supplier payment details (one EU VAT number + one IBAN each) in ten
live calls (Compliance only), one `VALID`/`INVALID` status per entry
plus the VAT company name and IBAN failure reason. Python + Node,
same free tier:

```bash
python3 recipes/batch-vat-iban-validation.py
node recipes/batch-vat-iban-validation.mjs
```

Same chain as an importable n8n workflow
([`recipes/batch-vat-iban-validation-n8n.json`](recipes/batch-vat-iban-validation-n8n.json))
and Make scenario
([`recipes/batch-vat-iban-validation-make.json`](recipes/batch-vat-iban-validation-make.json)) —
two valid Google Ireland entries (EUR + GBP accounts), three invalid
(unregistered DE VAT, checksum-typo IBAN, bad FR VAT + short IBAN);
valid 2, invalid 3, verdict `FAIL` — again by design, and the recipe
documents two live quirks it found: the widely-copied Irish example
IBAN `IE29AIBK93104712345678` fails mod-97, and the VAT failure reason
flips to a VIES-timeout message when VIES is slow. See
[`recipes/README.md`](recipes/README.md) for the full recipe docs.

## Connect all three at once

One copy-paste wires all three servers into your MCP client —
[`mcp-configs/claude-desktop.json`](mcp-configs/claude-desktop.json),
[`mcp-configs/cursor.json`](mcp-configs/cursor.json),
[`mcp-configs/windsurf.json`](mcp-configs/windsurf.json).
Replace `YOUR_POLAR_API_KEY` with your Polar license key, or remove the
`Authorization` header to use the free tier (25 requests/day per IP, no key).

Want just one API? Each product folder has single-server configs in its
own `mcp-configs/` folder (same three clients) — see
[`QUICKSTART.md`](QUICKSTART.md).

## Cursor rules

[`cursor-rules/`](cursor-rules/) teaches Cursor's agent how to use the three
APIs correctly — endpoints, field names, thresholds, and the gotchas that
have bitten every client built so far (the email score field is
`deliverabilityScore`, not `score`; the VAT failure reason is
non-deterministic; a single-token sanctions hit never matches at the 0.8
threshold). Copy the four `.mdc` files into your project's
`.cursor/rules/` — no key needed on the free tier. Verified by
`scripts/verify-cursor-rules.sh` (frontmatter, live `/openapi.json` paths,
gotcha strings, one live smoke call per product).

## Windsurf rules

[`windsurf-rules/`](windsurf-rules/) is the same teaching pack for
Windsurf's Cascade — four `.md` rules with `trigger: model_decision` so
Cascade applies each when the task matches. Copy them into your project's
`.windsurf/rules/`; the connection config is
[`mcp-configs/windsurf.json`](mcp-configs/windsurf.json). Verified by
`scripts/verify-windsurf-rules.sh` (same checks as the Cursor pack, plus a
guard that no Cursor `alwaysApply` frontmatter leaked in).

## Claude Code rules

[`claude-code/`](claude-code/) is the same teaching pack for Claude Code
— four plain-Markdown instruction files with no frontmatter at all.
Import them from your project's `CLAUDE.md` with four `@claude-code/...`
lines, or paste them straight into `CLAUDE.md`; the connection config is
[`mcp-configs/claude-desktop.json`](mcp-configs/claude-desktop.json).
Verified by `scripts/verify-claude-code-rules.sh` (plain-Markdown guard
against Cursor/Windsurf syntax leaking in, live `/openapi.json` paths,
gotcha strings, one live smoke call per product).

## RapidAPI developer kits

[`rapidapi/`](rapidapi/) has copy-paste kits for the RapidAPI listings —
[Web Markdown](https://rapidapi.com/omnilertlab/api/omnilertlab-web-markdown?utm_source=github&utm_medium=distribution&utm_campaign=rapidapi-web-markdown)
(`omnilertlab-web-markdown.p.rapidapi.com`) and
[Domain Trust](https://rapidapi.com/omnilertlab/api/omnilertlab-domain-trust?utm_source=github&utm_medium=distribution&utm_campaign=rapidapi-domain-trust)
(`omnilertlab-domain-trust.p.rapidapi.com`): a RAG ingestion guide, a pre-send email gate, runnable
TypeScript/Python examples, and importable n8n workflows. Auth is
`X-RapidAPI-Key` + `X-RapidAPI-Host`; the BASIC free tier is
25 requests/day, hard limit (verify quotas on the listing).

## Pricing

Free tier on every product: **25 requests/day per IP, no key, no card.**

| Product | Pro | Ultra | Mega |
|---|---|---|---|
| Compliance API | $15/mo — 10,000 req/mo | $49/mo — 50,000 req/mo | $99/mo — 150,000 req/mo |
| Domain Trust API | $12/mo — 10,000 req/mo | $39/mo — 50,000 req/mo | $89/mo — 150,000 req/mo |
| Web Markdown API | $12/mo — 10,000 req/mo | $39/mo — 50,000 req/mo | $89/mo — 150,000 req/mo |

Paid plans authenticate with `Authorization: Bearer <api_key>` or
`X-API-Key: <api_key>`.

> **Where to subscribe**
> RapidAPI Hub: [Compliance](https://rapidapi.com/omnilertlab/api/omnilertlab-compliance) ·
> [Domain Trust](https://rapidapi.com/omnilertlab/api/omnilertlab-domain-trust) ·
> [Web Markdown](https://rapidapi.com/omnilertlab/api/omnilertlab-web-markdown)
> Polar.sh checkouts — Compliance: [Pro $15/mo](https://buy.polar.sh/polar_cl_z9rhda5CbPUa3TetdL9pmEStApV6xROhK83ra01dlix) ·
> [Ultra $49/mo](https://buy.polar.sh/polar_cl_mPnL1vS4kx61wiyzcVSeqNhDK2Nqr5Agbcu8b0qPzwG) ·
> [Mega $99/mo](https://buy.polar.sh/polar_cl_I5Z64yEyrAaHfdMC9LKn55pbKTpnz2wSlp0HE221Xil) ·
> Domain Trust: [Pro $12/mo](https://buy.polar.sh/polar_cl_18YICLvFkP5mSiq7mbqB8l0eqGEhWuCdUYmcO296Ewm) ·
> [Ultra $39/mo](https://buy.polar.sh/polar_cl_RIuQSEmqjOPGrsqKUT5MfDVgcHxnfwsGTwQgu2lZBNB) ·
> [Mega $89/mo](https://buy.polar.sh/polar_cl_GvMhJF2eRTWK8t9tCv7ICJ1jzLtLUN98VuCrX1Ck1j5) ·
> Web Markdown: [Pro $12/mo](https://buy.polar.sh/polar_cl_5QE1eSEIoKXsTyldf5RsOvNNLwyQviB1E5PNc3uazWg) ·
> [Ultra $39/mo](https://buy.polar.sh/polar_cl_W7bopShIqZnEGy9xRME68FLqRmbgw9uWeLhOz0LTn6I) ·
> [Mega $89/mo](https://buy.polar.sh/polar_cl_HHFKCXvuMyTOmIxieClRTBrCvZmSrQ8yfZtvx2azvJ6)

## MCP (Remote, Streamable HTTP)

Point any MCP client at the live `/mcp` URL. The free tier allows a small
read-only quota per day for discovery; paid keys unlock Pro/Team limits.
Connect all three at once from [`mcp-configs/`](mcp-configs/) (one file per
client), or one product at a time from each product's `mcp-configs/` folder.
Replace `YOUR_POLAR_API_KEY` with your key (or remove the `Authorization`
header to use the free tier).

## OpenAPI

Each Worker serves a machine-readable OpenAPI 3.1 spec at `/openapi.json`:

- https://omnilert-compliance-api.yazduniaca.workers.dev/openapi.json
- https://omnilert-domain-trust-api.yazduniaca.workers.dev/openapi.json
- https://omnilert-web-markdown-api.yazduniaca.workers.dev/openapi.json

## Status notes (2026-12-04)

- Compliance sanctions screening serves **25,933 live entities** (19,630
  OFAC SDN + 6,303 EU consolidated list) from Cloudflare D1, synced daily.
- EU VAT validation checks the official VIES service live (REST API first,
  SOAP fallback), with structural-only fallback only when VIES is
  unreachable (`viesChecked: false`).

## Contact

OmniLertLab — omnilertlab@gmail.com
