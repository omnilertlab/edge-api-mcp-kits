# Quickstart — Domain Trust API (email & domain deliverability)

Live: https://omnilert-domain-trust-api.yazduniaca.workers.dev
Free tier: **25 requests/day per IP, no key, no card.**
Paid: Pro $12/mo (10k req/mo) · Ultra $39/mo (50k) · Mega $89/mo (150k),
`Authorization: Bearer <api_key>`.

## curl (no key)

```bash
curl "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/email/verify?email=hello@example.com"
curl "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/domain/audit?domain=example.com"
```

Verified live 2026-12-03: email `hello@example.com` scores 45
(no MX records; role account); domain `example.com` scores 75
(SPF + DMARC found, no MX). Full outputs in
[`examples/sample-response.json`](examples/sample-response.json).

## MCP (Claude Desktop / Cursor / Windsurf)

Single-server configs in [`mcp-configs/`](mcp-configs/) — copy one file
into your client. Replace `YOUR_POLAR_API_KEY` with your Polar license
key, or delete the `Authorization` header for the free tier. Tools:
`verify_email_deliverability`, `audit_domain_trust`.
Endpoint: https://omnilert-domain-trust-api.yazduniaca.workers.dev/mcp

## Code

```bash
python3 examples/python-quickstart.py
node    examples/node-quickstart.mjs
```

Dependency-free; set `OMNILERT_API_KEY` for a paid plan.

## n8n / Make

Importable starter: [`n8n-workflow.json`](n8n-workflow.json)
(Webhook → Verify Email → Audit Domain) or
[`make-workflow.json`](make-workflow.json). No credentials on the free tier.

## Subscribe

- Polar: [Pro $12/mo](https://buy.polar.sh/polar_cl_18YICLvFkP5mSiq7mbqB8l0eqGEhWuCdUYmcO296Ewm) ·
  [Ultra $39/mo](https://buy.polar.sh/polar_cl_RIuQSEmqjOPGrsqKUT5MfDVgcHxnfwsGTwQgu2lZBNB) ·
  [Mega $89/mo](https://buy.polar.sh/polar_cl_GvMhJF2eRTWK8t9tCv7ICJ1jzLtLUN98VuCrX1Ck1j5)
- RapidAPI: https://rapidapi.com/omnilertlab/api/omnilertlab-domain-trust
- OpenAPI: https://omnilert-domain-trust-api.yazduniaca.workers.dev/openapi.json

Full reference: [`README.md`](README.md). All three APIs at once:
[`../QUICKSTART.md`](../QUICKSTART.md).
