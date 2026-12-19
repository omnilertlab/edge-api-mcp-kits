# OmniLertLab on RapidAPI — Web Markdown & Domain Trust

Developer kits for the two OmniLertLab APIs listed on RapidAPI Hub.
Subscribe first, then call the RapidAPI host with your own key:

| API | RapidAPI listing | `X-RapidAPI-Host` |
|---|---|---|
| Web Markdown | https://rapidapi.com/omnilertlab/api/omnilertlab-web-markdown?utm_source=github&utm_medium=distribution&utm_campaign=rapidapi-web-markdown | `omnilertlab-web-markdown.p.rapidapi.com` |
| Domain Trust | https://rapidapi.com/omnilertlab/api/omnilertlab-domain-trust?utm_source=github&utm_medium=distribution&utm_campaign=rapidapi-domain-trust | `omnilertlab-domain-trust.p.rapidapi.com` |

## Authentication (RapidAPI)

Every request sends exactly two auth headers:

- `X-RapidAPI-Key: <your RapidAPI key>` — from your RapidAPI dashboard;
  keep it in an environment variable (`RAPIDAPI_KEY` in these examples),
  never commit a real key.
- `X-RapidAPI-Host: <host from the table above>`

```bash
export RAPIDAPI_KEY="<your RapidAPI key>"
curl "https://omnilertlab-web-markdown.p.rapidapi.com/v1/markdown?url=https://example.com" \
  -H "X-RapidAPI-Key: $RAPIDAPI_KEY" \
  -H "X-RapidAPI-Host: omnilertlab-web-markdown.p.rapidapi.com"
curl "https://omnilertlab-domain-trust.p.rapidapi.com/v1/email/verify?email=test@gmail.com" \
  -H "X-RapidAPI-Key: $RAPIDAPI_KEY" \
  -H "X-RapidAPI-Host: omnilertlab-domain-trust.p.rapidapi.com"
```

Direct (non-RapidAPI) Polar subscriptions authenticate against the
Workers instead with `Authorization: Bearer <api_key>` or
`X-API-Key: <api_key>`. `X-RapidAPI-Proxy-Secret` is a server-side
verification header RapidAPI adds when proxying — clients never send it.

## Quotas (RapidAPI Hub, verified 2026-12-18; verify on listing)

| Plan | Price | Quota |
|---|---|---|
| BASIC | $0 | 25 requests/day, hard limit |
| PRO | $12/mo | 10,000 requests/month, hard limit |
| ULTRA | $39/mo | 50,000 requests/month, hard limit |
| MEGA | $89/mo | 150,000 requests/month, hard limit |

The BASIC free tier is **25 requests/day**, hard limit. All tiers are
hard limit (no per-request overage shown); verify quotas on the listing. Exhausting a
tier returns `429`; upgrade or wait for the window to reset.

## Endpoints

Web Markdown (`https://omnilertlab-web-markdown.p.rapidapi.com`):

- `GET /v1/markdown?url=<public-url>` — clean Markdown plus `title`,
  `canonical`, `wordCount`, `tokenEstimate`, `links`.
- `GET /v1/ai-audit?url=<public-url>` — 0–100 AI-readiness `score`
  (llms.txt, robots.txt AI rules, JSON-LD, Open Graph, Schema.org)
  and `recommendations`.

Domain Trust (`https://omnilertlab-domain-trust.p.rapidapi.com`):

- `GET /v1/email/verify?email=<address>` — syntax, role-account and
  disposable-domain checks, live MX/SPF, `deliverabilityScore` (0–100).
- `GET /v1/domain/audit?domain=<domain>` — SPF, DMARC, DKIM selectors,
  MX, CAA, DNS, RDAP, HTTPS, a 0–100 `score` and actionable `fixes`.

All endpoints return `{ ok, data, meta }` on success, `400` for a
missing or invalid parameter, `401` for a bad key, and `429` when the
subscribed tier is exhausted.

## Guides, examples, workflows

- [`web-markdown-rag-guide.md`](web-markdown-rag-guide.md) — TypeScript
  and Python clients plus a heading-aware chunking recipe for RAG.
- [`domain-trust-guide.md`](domain-trust-guide.md) — TypeScript and
  Python clients with pre-send gating logic.
- [`examples/web-markdown-rag.ts`](examples/web-markdown-rag.ts) /
  [`examples/web-markdown-rag.py`](examples/web-markdown-rag.py) —
  runnable RAG ingestion example (`RAPIDAPI_KEY` env var).
- [`examples/domain-trust-gate.ts`](examples/domain-trust-gate.ts) /
  [`examples/domain-trust-gate.py`](examples/domain-trust-gate.py) —
  runnable pre-send gate example (`RAPIDAPI_KEY` env var).
- [`n8n-web-markdown-rag.json`](n8n-web-markdown-rag.json) — importable
  n8n workflow: fetch Markdown, split into heading-aware chunks.
- [`n8n-domain-trust-gate.json`](n8n-domain-trust-gate.json) — importable
  n8n workflow: verify an email, branch on the deliverability score.

Custom integration help: https://omnilert.tech/?utm_source=github&utm_medium=distribution&utm_campaign=rapidapi-assets
