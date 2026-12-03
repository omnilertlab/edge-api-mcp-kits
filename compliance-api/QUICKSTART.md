# Quickstart — Compliance API (sanctions, EU VAT, IBAN)

Live: https://omnilert-compliance-api.yazduniaca.workers.dev
Free tier: **25 requests/day per IP, no key, no card.**
Paid: Pro $15/mo (10k req/mo) · Ultra $49/mo (50k) · Mega $99/mo (150k),
`Authorization: Bearer <api_key>`.

## curl (no key)

```bash
curl "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/sanctions/screen?name=Vladimir%20Putin"
curl "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/vat/validate?vatNumber=IE6388047V"
curl "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/iban/validate?iban=GB29NWBK60161331926819"
```

Verified live 2026-12-03: sanctions screen returns 2 matches over
25,933 live entities (OFAC SDN + EU list, D1); VAT `IE6388047V` valid
(`GOOGLE IRELAND LIMITED`, live VIES check); IBAN valid. Full outputs in
[`examples/sample-response.json`](examples/sample-response.json).

## MCP (Claude Desktop / Cursor / Windsurf)

Single-server configs in [`mcp-configs/`](mcp-configs/) — copy one file
into your client. Replace `YOUR_POLAR_API_KEY` with your Polar license
key, or delete the `Authorization` header for the free tier. Tools:
`screen_sanctions`, `validate_eu_vat`, `validate_iban`.
Endpoint: https://omnilert-compliance-api.yazduniaca.workers.dev/mcp

## Code

```bash
python3 examples/python-quickstart.py
node    examples/node-quickstart.mjs
```

Dependency-free; set `OMNILERT_API_KEY` for a paid plan.

## n8n / Make

Importable starter: [`n8n-workflow.json`](n8n-workflow.json)
(Webhook → Screen Sanctions → Validate VAT → Validate IBAN) or
[`make-workflow.json`](make-workflow.json). No credentials on the free tier.

## Subscribe

- Polar: [Pro $15/mo](https://buy.polar.sh/polar_cl_z9rhda5CbPUa3TetdL9pmEStApV6xROhK83ra01dlix) ·
  [Ultra $49/mo](https://buy.polar.sh/polar_cl_mPnL1vS4kx61wiyzcVSeqNhDK2Nqr5Agbcu8b0qPzwG) ·
  [Mega $99/mo](https://buy.polar.sh/polar_cl_I5Z64yEyrAaHfdMC9LKn55pbKTpnz2wSlp0HE221Xil)
- RapidAPI: https://rapidapi.com/omnilertlab/api/omnilertlab-compliance
- OpenAPI: https://omnilert-compliance-api.yazduniaca.workers.dev/openapi.json

Full reference: [`README.md`](README.md). All three APIs at once:
[`../QUICKSTART.md`](../QUICKSTART.md).
