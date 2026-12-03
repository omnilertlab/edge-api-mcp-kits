# Web Markdown API — Webpage-to-Markdown & AI-Readiness Audit

![Web Markdown API logo](logo.svg)

Live: https://omnilert-web-markdown-api.yazduniaca.workers.dev
OpenAPI: https://omnilert-web-markdown-api.yazduniaca.workers.dev/openapi.json
MCP: https://omnilert-web-markdown-api.yazduniaca.workers.dev/mcp

Convert any public webpage to clean Markdown (headings, links, tables,
code blocks) and audit AI-readiness: llms.txt, robots.txt AI-crawler
rules, JSON-LD, Open Graph and Schema.org, with a 0–100 score and concrete
recommendations. Built for AI agents, RAG pipelines, n8n/Make
automations and SEO teams. Zero headless browser — streaming HTMLRewriter
on the edge.

## Endpoints

### GET /v1/markdown

| Param | Required | Description |
|---|---|---|
| `url` | yes | Public http(s) URL of the webpage to convert |

```bash
curl "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/markdown?url=https://example.com"
```

Real response (2026-11-30):

```json
{"ok":true,"data":{"url":"https://example.com/","canonical":"https://example.com/","title":"Example Domain","markdown":"This domain is for use in documentation examples without needing permission. This is not a service; avoid relying on it for testing and monitoring purposes.","wordCount":25,"tokenEstimate":34,"links":[],"source":"live"},"meta":{"latencyMs":340,"sourceUpdatedAt":null,"requestId":"8a856dbd-4a71-422f-9b20-a2e6b7fda5d7"}}
```

### GET /v1/ai-audit

| Param | Required | Description |
|---|---|---|
| `url` | yes | Public http(s) URL of the page to audit |

```bash
curl "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/ai-audit?url=https://example.com"
```

Real response (2026-11-30):

```json
{"ok":true,"data":{"url":"https://example.com/","signals":{"llmsTxt":{"found":false,"content":null},"robotsTxt":{"found":false,"content":null,"aiRules":[]},"jsonLd":{"found":false,"types":[]},"openGraph":{"found":false,"tags":[]},"schemaOrg":{"found":false,"types":[]}},"score":0,"recommendations":["Add /llms.txt at the site root with a concise Markdown summary of the site's content for LLM crawlers.","Add a robots.txt at the site root so crawlers (including AI crawlers) can discover crawl rules.","Add JSON-LD structured data (<script type=\"application/ld+json\">) describing the page content.","Add Open Graph meta tags (og:title, og:description, og:image) so link previews and AI summarizers can identify the page.","Add Schema.org markup (itemtype attributes or JSON-LD @type) so the page content is machine-typed."]},"meta":{"latencyMs":266,"sourceUpdatedAt":null,"requestId":"5bd375da-6f39-4032-bf2c-e8b5b6da6246"}}
```

## MCP tools (`/mcp`, Streamable HTTP)

| Tool | Description |
|---|---|
| `webpage_to_markdown` | Fetch a public webpage and convert it to clean Markdown |
| `audit_ai_readiness` | Audit a page for AI readiness (llms.txt, robots.txt, JSON-LD, OG, Schema.org) |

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
> RapidAPI Hub: https://rapidapi.com/omnilertlab/api/omnilertlab-web-markdown
> Polar.sh checkouts: [Pro $12/mo](https://buy.polar.sh/polar_cl_5QE1eSEIoKXsTyldf5RsOvNNLwyQviB1E5PNc3uazWg) ·
> [Ultra $39/mo](https://buy.polar.sh/polar_cl_W7bopShIqZnEGy9xRME68FLqRmbgw9uWeLhOz0LTn6I) ·
> [Mega $89/mo](https://buy.polar.sh/polar_cl_HHFKCXvuMyTOmIxieClRTBrCvZmSrQ8yfZtvx2azvJ6)

## SDK quickstarts

- [`examples/python-quickstart.py`](examples/python-quickstart.py)
- [`examples/node-quickstart.mjs`](examples/node-quickstart.mjs)
- [`examples/sample-response.json`](examples/sample-response.json)
