# Compliance API — Sanctions, EU VAT & IBAN Verification

![Compliance API logo](logo.svg)

Live: https://omnilert-compliance-api.yazduniaca.workers.dev
OpenAPI: https://omnilert-compliance-api.yazduniaca.workers.dev/openapi.json
MCP: https://omnilert-compliance-api.yazduniaca.workers.dev/mcp

Fast sanctions screening (OFAC SDN + EU consolidated list), EU VAT
validation via official VIES, and ISO 13616 IBAN checksum validation.
Built for fintech onboarding, B2B SaaS and AI finance agents.

> Status 2026-11-30: sanctions screening serves **25,932 live entities**
> (19,629 OFAC SDN + 6,303 EU consolidated list) from Cloudflare D1,
> synced daily. VAT validation checks the official VIES service live
> (REST API first, SOAP fallback).

## Endpoints

### GET /v1/sanctions/screen

| Param | Required | Description |
|---|---|---|
| `name` | yes | Person or entity name to screen |
| `country` | no | ISO country code filter, e.g. `RU` |
| `threshold` | no | Fuzzy match threshold 0–1, default `0.8` |

```bash
curl "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/sanctions/screen?name=Vladimir%20Putin"
```

Real response (2026-11-30):

```json
{"ok":true,"data":{"query":"Vladimir Putin","country":null,"threshold":0.8,"matchCount":2,"matches":[{"name":"Vladimir Vladimirovich PUTIN","matchedName":"Vladimir PUTIN","aliases":["Vladimir PUTIN"],"type":"individual","country":"RU","programs":["RUSSIA-EO14024"],"list":"OFAC-SDN","score":1},{"name":"Vladimir Anatolyevich TYURIN","matchedName":"Vladimir TURIN","aliases":["Vladimir TURIN","Vladimir TYURIN"],"type":"individual","country":"RU","programs":["TCO"],"list":"OFAC-SDN","score":0.857}],"source":"d1-live","entityCount":25932},"meta":{"latencyMs":429,"sourceUpdatedAt":"2026-11-30","requestId":"40a1fe2c-d830-4596-8b2e-389d436e4261"}}
```

(The second match's alias list is trimmed here for readability; the live
response returns the full alias list.)

### GET /v1/vat/validate

| Param | Required | Description |
|---|---|---|
| `vatNumber` | yes* | VAT number including country code, e.g. `IE6388047V` |
| `country` | no | 2-letter country code for the split form, e.g. `IE` with `?vat=6388047V` |
| `vat` | no | VAT ID without country code, used together with `country` |

*One of `vatNumber`, or `country` + `vat`, is required. Accepted forms: `?vatNumber=IE6388047V`, `?country=IE&vat=6388047V`, `?country=IE&vatNumber=6388047V`.

```bash
curl "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/vat/validate?vatNumber=IE6388047V"
```

Real response (2026-11-30, live VIES check):

```json
{"ok":true,"data":{"valid":true,"vatNumber":"IE6388047V","countryCode":"IE","vatId":"6388047V","structuralValid":true,"viesChecked":true,"viesValid":true,"name":"GOOGLE IRELAND LIMITED","address":"3RD FLOOR, GORDON HOUSE, BARROW STREET, DUBLIN 4","source":"vies-cache-24h","reason":null},"meta":{"latencyMs":419,"sourceUpdatedAt":"2026-11-30","requestId":"f1be6797-88aa-45e6-a107-41481a1d23fa"}}
```

### GET /v1/iban/validate

| Param | Required | Description |
|---|---|---|
| `iban` | yes | IBAN to validate, e.g. `GB29NWBK60161331926819` |

```bash
curl "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/iban/validate?iban=GB29NWBK60161331926819"
```

Real response (2026-11-30):

```json
{"ok":true,"data":{"valid":true,"iban":"GB29NWBK60161331926819","formatted":"GB29 NWBK 6016 1331 9268 19","country":"GB","checkDigits":"29","bankCode":"NWBK60","branchCode":null,"accountNumber":"161331926819","reason":null},"meta":{"latencyMs":358,"sourceUpdatedAt":null,"requestId":"cd42969c-94f5-434f-989e-17dc61c91ccb"}}
```

## MCP tools (`/mcp`, Streamable HTTP)

| Tool | Description |
|---|---|
| `screen_sanctions` | Screen a name against OFAC SDN and EU sanctions lists |
| `validate_eu_vat` | Validate an EU VAT number via VIES |
| `validate_iban` | Validate an IBAN (ISO 13616 mod-97) |

Copy-paste configs are in [`mcp-configs/`](mcp-configs/). Replace
`YOUR_POLAR_API_KEY` with your key, or remove the header for the free tier.

## Pricing

Free: 25 requests/day per IP, no key, no card.

| Tier | Price | Requests/month |
|---|---|---|
| Pro | $15/mo | 10,000 |
| Ultra | $49/mo | 50,000 |
| Mega | $99/mo | 150,000 |

Paid plans authenticate with `Authorization: Bearer <api_key>` or
`X-API-Key: <api_key>`.

> **Where to subscribe**
> RapidAPI Hub: https://rapidapi.com/omnilertlab/api/omnilertlab-compliance
> Polar.sh checkouts: [Pro $15/mo](https://buy.polar.sh/polar_cl_z9rhda5CbPUa3TetdL9pmEStApV6xROhK83ra01dlix) ·
> [Ultra $49/mo](https://buy.polar.sh/polar_cl_mPnL1vS4kx61wiyzcVSeqNhDK2Nqr5Agbcu8b0qPzwG) ·
> [Mega $99/mo](https://buy.polar.sh/polar_cl_I5Z64yEyrAaHfdMC9LKn55pbKTpnz2wSlp0HE221Xil)

## SDK quickstarts

- [`examples/python-quickstart.py`](examples/python-quickstart.py)
- [`examples/node-quickstart.mjs`](examples/node-quickstart.mjs)
- [`examples/sample-response.json`](examples/sample-response.json)
