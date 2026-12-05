# OmniLertLab Web Markdown API — instructions for Claude Code

Use these rules whenever the task involves fetching a webpage as
Markdown for an LLM, or auditing a site's AI-readiness (llms.txt,
robots.txt, structured data).

Base URL: `https://omnilert-web-markdown-api.yazduniaca.workers.dev`
MCP server: the same base URL + `/mcp`. Tools: `webpage_to_markdown`,
`audit_ai_readiness`. Prefer the MCP tools when the MCP server is
connected; otherwise call the REST endpoints below with curl or fetch.
Free tier: 25 requests/day per IP, no key. Paid plans authenticate with
`Authorization: Bearer <Polar license key>` or `X-API-Key: <key>`.

## Webpage to Markdown

Call `GET /v1/markdown?url=<url>`.

- The endpoint returns the page as clean Markdown with boilerplate
  stripped (pure TypeScript, HTMLRewriter). The response carries
  `wordCount` and `tokenEstimate`.
- Results are cached for 5 minutes via the Cache API — fetching the same
  URL again inside the window returns the cached copy.
- Reference point: `https://example.com` converts to 25 words. Large
  homepages return large bodies; prefer the Node recipe or curl over
  Python `urllib` here — some egress paths truncate large Python
  responses mid-body (`IncompleteRead`).

## AI-readiness audit

Call `GET /v1/ai-audit?url=<url>`.

- The audit scores 0–100 from five signals, all reported in the
  `signals` object: `llms.txt` present, `robots.txt` present, JSON-LD
  present, Open Graph present, Schema.org present.
- A missing `llms.txt` is the most common single gap on otherwise strong
  sites. A score of 0 with a full signals object is a real result — the
  site exposes none of the five signals — not an error.
- Reference points: `cloudflare.com` scores 100, `fastly.com` scores
  100, `akamai.com` scores 70 (no llms.txt).

## Recipes that use this API

- `recipes/supplier-onboarding.py` / `.mjs` — homepage as Markdown
  inside a six-call supplier gate.
- `recipes/customer-kyc.py` / `.mjs` — the AI-readiness audit gates the
  customer check.
- `recipes/competitor-ai-benchmark.py` / `.mjs` — AI-readiness ranking
  across three rival homepages.
- `recipes/prospect-domain-audit.py` / `.mjs` — AI-readiness + Markdown
  per prospect in a batch qualification list.
