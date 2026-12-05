# Cursor rules — OmniLertLab Edge APIs

Four [Cursor rules](https://docs.cursor.com/context/rules) (`.mdc`) that teach
Cursor's agent how to use the three Edge APIs correctly — the endpoints, the
field names, the thresholds, and the gotchas that have bitten every client
built so far. They complement the connection configs in
[`mcp-configs/`](../mcp-configs/) (which wire the servers in) by telling the
agent *how* to call them.

## Install

Copy the files into your project's `.cursor/rules/` folder:

```bash
mkdir -p .cursor/rules
cp cursor-rules/*.mdc .cursor/rules/
```

Cursor picks them up automatically. Each rule has `alwaysApply: false` and a
`description`, so the agent applies it when the task matches — screening a
name, validating a VAT number, checking an email, fetching a page as
Markdown, or running one of the `recipes/`.

No key needed on the free tier (25 requests/day per IP per product). For paid
plans set `OMNILERT_API_KEY` (recipes) or add the `Authorization: Bearer`
header from [`mcp-configs/cursor.json`](../mcp-configs/cursor.json).

## The rules

| File | Covers |
|---|---|
| [`omnilert-compliance.mdc`](omnilert-compliance.mdc) | Sanctions screening (threshold 0.8, single-token cap), EU VAT via VIES, IBAN mod-97 |
| [`omnilert-domain-trust.mdc`](omnilert-domain-trust.mdc) | Email verification (`deliverabilityScore`, not `score`), domain audit (`score`) |
| [`omnilert-web-markdown.mdc`](omnilert-web-markdown.mdc) | Webpage-to-Markdown (5-min cache), AI-readiness audit (llms.txt, robots.txt, JSON-LD, OG, Schema.org) |
| [`omnilert-recipes.mdc`](omnilert-recipes.mdc) | Which of the six `recipes/` to use, verdict rules, exit codes, the Python egress-gate note |

## Verify

```bash
bash scripts/verify-cursor-rules.sh
```

Checks frontmatter (`description` + `alwaysApply: false`), that every Worker
URL and `/v1/...` path named in a rule exists in the live `/openapi.json`,
that the gotcha strings are present, and runs one live smoke call per
product to prove the examples in the rules work.
