# Domain Trust API — Email & Domain Deliverability Audit

![Domain Trust API logo](logo.svg)

Live: https://omnilert-domain-trust-api.yazduniaca.workers.dev
OpenAPI: https://omnilert-domain-trust-api.yazduniaca.workers.dev/openapi.json
MCP: https://omnilert-domain-trust-api.yazduniaca.workers.dev/mcp

Email deliverability verification (syntax, role account, disposable
domain, live MX / SPF) and full domain trust audits (SPF, DMARC, DKIM, MX,
CAA, DNS, RDAP age, HTTPS) with 0–100 scores and actionable fixes. Built
for cold-outreach platforms, CRM enrichment, lead-gen agencies and AI
sales agents.

## Endpoints

### GET /v1/email/verify

| Param | Required | Description |
|---|---|---|
| `email` | yes | Email address to verify, e.g. `hello@example.com` |

```bash
curl "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/email/verify?email=hello@example.com"
```

Real response (2026-11-30):

```json
{"ok":true,"data":{"email":"hello@example.com","domain":"example.com","syntaxValid":true,"roleAccount":true,"disposable":false,"mxRecords":[],"mxProvider":"None","deliverabilityScore":45,"checks":{"syntax":true,"mx":false,"spfHint":false,"disposable":false,"roleAccount":true},"reason":"Deliverability concerns: domain has no MX records; role account (not a named person)."},"meta":{"latencyMs":390,"sourceUpdatedAt":null,"requestId":"468fe386-5f88-4dc4-b517-58fe217ac2f6"}}
```

### GET /v1/domain/audit

| Param | Required | Description |
|---|---|---|
| `domain` | yes | Domain to audit, e.g. `example.com` |

```bash
curl "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/domain/audit?domain=example.com"
```

Real response (2026-11-30):

```json
{"ok":true,"data":{"domain":"example.com","spf":{"found":true,"record":"v=spf1 -all","mechanisms":["-all"],"valid":true},"dmarc":{"found":true,"record":"v=DMARC1;p=reject;sp=reject;adkim=s;aspf=s","policy":"reject"},"dkim":{"selectorsChecked":["default","google","selector1","selector2","k1","mail","s1","s2"],"selectorsFound":["default","google","selector1","selector2","k1","mail","s1","s2"]},"mx":{"records":[],"provider":"None"},"caa":{"records":[]},"dns":{"aRecords":["172.66.147.243","104.20.23.154"],"aaaaRecords":["2606:4700:10::6814:179a","2606:4700:10::ac42:93f3"]},"rdap":null,"https":{"reachable":true,"finalUrl":"https://example.com","status":200,"redirects":0},"score":75,"fixes":["Add MX records so the domain can receive email.","RDAP registration data was not found; check the domain is registered and RDAP is reachable."]},"meta":{"latencyMs":430,"sourceUpdatedAt":null,"requestId":"df7e1a7c-9e06-46c4-91e3-3af5ddd9d3d6"}}
```

## MCP tools (`/mcp`, Streamable HTTP)

| Tool | Description |
|---|---|
| `verify_email_deliverability` | Verify an email: syntax, role account, disposable domain, live MX/SPF, 0–100 score |
| `audit_domain_trust` | Audit a domain: SPF, DMARC, DKIM, MX, CAA, DNS, RDAP age, HTTPS, 0–100 score |

Copy-paste configs are in [`mcp-configs/`](mcp-configs/). Replace
`YOUR_POLAR_API_KEY` with your key, or remove the header for the free tier.

## Pricing

Free: 25 requests/day per IP, no key, no card.

| Tier | Price | Requests/month |
|---|---|---|
| Pro | $12/mo | 10,000 |
| Ultra | $39/mo | 50,000 |
| Mega | $89/mo | 150,000 |

Paid plans authenticate with `Authorization: Bearer <api_key>` or
`X-API-Key: <api_key>`.

> **Where to subscribe**
> RapidAPI Hub: https://rapidapi.com/omnilertlab/api/omnilertlab-domain-trust
> Polar.sh checkouts: [Pro $12/mo](https://buy.polar.sh/polar_cl_18YICLvFkP5mSiq7mbqB8l0eqGEhWuCdUYmcO296Ewm) ·
> [Ultra $39/mo](https://buy.polar.sh/polar_cl_RIuQSEmqjOPGrsqKUT5MfDVgcHxnfwsGTwQgu2lZBNB) ·
> [Mega $89/mo](https://buy.polar.sh/polar_cl_GvMhJF2eRTWK8t9tCv7ICJ1jzLtLUN98VuCrX1Ck1j5)

## SDK quickstarts

- [`examples/python-quickstart.py`](examples/python-quickstart.py)
- [`examples/node-quickstart.mjs`](examples/node-quickstart.mjs)
- [`examples/sample-response.json`](examples/sample-response.json)
