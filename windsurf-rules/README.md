# Windsurf rules — OmniLertLab Edge APIs

Four [Windsurf rules](https://docs.windsurf.com/windsurf/rules) (`.md`)
that teach Cascade how to use the three Edge APIs correctly — the endpoints,
the field names, the thresholds, and the gotchas that have bitten every
client built so far. They complement the connection config in
[`mcp-configs/windsurf.json`](../mcp-configs/windsurf.json) (which wires the
servers into Cascade) by telling the agent *how* to call them. The Cursor
equivalent lives in [`cursor-rules/`](../cursor-rules/); the facts are the
same, the wording and frontmatter are Windsurf's.

## Install

Copy the files into your project's `.windsurf/rules/` folder:

```bash
mkdir -p .windsurf/rules
cp windsurf-rules/*.md .windsurf/rules/
```

Windsurf picks them up automatically. Each rule has
`trigger: model_decision` and a `description`, so Cascade applies it when
the task matches — screening a name, validating a VAT number, checking an
email, fetching a page as Markdown, or running one of the `recipes/`.

No key needed on the free tier (25 requests/day per IP per product). For paid
plans set `OMNILERT_API_KEY` (recipes) or add the `Authorization: Bearer`
header from [`mcp-configs/windsurf.json`](../mcp-configs/windsurf.json).

## The rules

| File | Covers |
|---|---|
| [`omnilert-compliance.md`](omnilert-compliance.md) | Sanctions screening (threshold 0.8, single-token cap), EU VAT via VIES, IBAN mod-97 |
| [`omnilert-domain-trust.md`](omnilert-domain-trust.md) | Email verification (`deliverabilityScore`, not `score`), domain audit (`score`) |
| [`omnilert-web-markdown.md`](omnilert-web-markdown.md) | Webpage-to-Markdown (5-min cache), AI-readiness audit (llms.txt, robots.txt, JSON-LD, OG, Schema.org) |
| [`omnilert-recipes.md`](omnilert-recipes.md) | Which of the six `recipes/` to use, verdict rules, exit codes, the Python egress-gate note |

## Verify

```bash
bash scripts/verify-windsurf-rules.sh
```

Checks frontmatter (`trigger: model_decision` + non-empty `description`),
that every named Worker base URL is one of the three live bases, that every
`/v1/...` path exists in the live `/openapi.json`, that the gotcha strings
are present, that every named `recipes/*.py` exists — then one live smoke
call per product.
