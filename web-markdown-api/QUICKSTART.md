# Quickstart — Web Markdown API (webpage → Markdown, AI-readiness)

Live: https://omnilert-web-markdown-api.yazduniaca.workers.dev
Free tier: **25 requests/day per IP, no key, no card.**
Paid: Pro $12/mo (10k req/mo) · Ultra $39/mo (50k) · Mega $89/mo (150k),
`Authorization: Bearer <api_key>`.

## curl (no key)

```bash
curl "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/markdown?url=https://example.com"
curl "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/ai-audit?url=https://example.com"
```

Verified live 2026-12-03: `example.com` converts to 25 words
("Example Domain", 34 token estimate); AI-readiness score 0
(no llms.txt, robots.txt, JSON-LD, Open Graph or Schema.org).
Full outputs in [`examples/sample-response.json`](examples/sample-response.json).

## MCP (Claude Desktop / Cursor / Windsurf)

Single-server configs in [`mcp-configs/`](mcp-configs/) — copy one file
into your client. Replace `YOUR_POLAR_API_KEY` with your Polar license
key, or delete the `Authorization` header for the free tier. Tools:
`webpage_to_markdown`, `audit_ai_readiness`.
Endpoint: https://omnilert-web-markdown-api.yazduniaca.workers.dev/mcp

## Code

```bash
python3 examples/python-quickstart.py
node    examples/node-quickstart.mjs
```

Dependency-free; set `OMNILERT_API_KEY` for a paid plan.

## n8n / Make

Importable starter: [`n8n-workflow.json`](n8n-workflow.json)
(Webhook → Webpage to Markdown → AI Readiness Audit) or
[`make-workflow.json`](make-workflow.json). No credentials on the free tier.

## Subscribe

- Polar: [Pro $12/mo](https://buy.polar.sh/polar_cl_5QE1eSEIoKXsTyldf5RsOvNNLwyQviB1E5PNc3uazWg) ·
  [Ultra $39/mo](https://buy.polar.sh/polar_cl_W7bopShIqZnEGy9xRME68FLqRmbgw9uWeLhOz0LTn6I) ·
  [Mega $89/mo](https://buy.polar.sh/polar_cl_HHFKCXvuMyTOmIxieClRTBrCvZmSrQ8yfZtvx2azvJ6)
- RapidAPI: https://rapidapi.com/omnilertlab/api/omnilertlab-web-markdown
- OpenAPI: https://omnilert-web-markdown-api.yazduniaca.workers.dev/openapi.json

Full reference: [`README.md`](README.md). All three APIs at once:
[`../QUICKSTART.md`](../QUICKSTART.md).
