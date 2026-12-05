# Claude Code rules — OmniLertLab Edge APIs

Four plain-Markdown instruction files that teach Claude Code how to use
the three Edge APIs correctly — the endpoints, the field names, the
thresholds, and the gotchas that have bitten every client built so far.
They complement the connection config in
[`mcp-configs/claude-desktop.json`](../mcp-configs/claude-desktop.json)
(which wires the servers into Claude) by telling the agent *how* to
call them. The Cursor equivalent lives in [`cursor-rules/`](../cursor-rules/)
and the Windsurf equivalent in [`windsurf-rules/`](../windsurf-rules/);
the facts are the same, the wording and format are Claude Code's —
plain Markdown, no frontmatter.

## Install

Claude Code reads `CLAUDE.md` from the project root (and nested
directories) automatically. Two ways to use this pack:

**Option A — import from your project's `CLAUDE.md`** (recommended;
the files stay in one place and updates flow through):

```markdown
@claude-code/omnilert-compliance.md
@claude-code/omnilert-domain-trust.md
@claude-code/omnilert-web-markdown.md
@claude-code/omnilert-recipes.md
```

Copy the `claude-code/` folder into your project first, then add those
four `@` lines to its `CLAUDE.md`.

**Option B — paste into `CLAUDE.md` directly:**

```bash
cat claude-code/omnilert-*.md >> CLAUDE.md
```

For a single global install, copy the files into `~/.claude/` and
reference them from `~/.claude/CLAUDE.md` the same way.

No key needed on the free tier (25 requests/day per IP per product).
For paid plans set `OMNILERT_API_KEY` (recipes) or add the
`Authorization: Bearer` header from
[`mcp-configs/claude-desktop.json`](../mcp-configs/claude-desktop.json).

## The rules

| File | Covers |
|---|---|
| [`omnilert-compliance.md`](omnilert-compliance.md) | Sanctions screening (threshold 0.8, single-token cap), EU VAT via VIES, IBAN mod-97 |
| [`omnilert-domain-trust.md`](omnilert-domain-trust.md) | Email verification (`deliverabilityScore`, not `score`), domain audit (`score`) |
| [`omnilert-web-markdown.md`](omnilert-web-markdown.md) | Webpage-to-Markdown (5-min cache), AI-readiness audit (llms.txt, robots.txt, JSON-LD, OG, Schema.org) |
| [`omnilert-recipes.md`](omnilert-recipes.md) | Which of the six `recipes/` to use, verdict rules, exit codes, the Python egress-gate note |

## Verify

```bash
bash scripts/verify-claude-code-rules.sh
```

Checks that the files are plain Markdown (no YAML frontmatter, no
Cursor `alwaysApply` or Windsurf `trigger:` lines leaked in), that
every named Worker base URL is one of the three live bases, that every
`/v1/...` path exists in the live `/openapi.json`, that the gotcha
strings are present, that every named `recipes/*.py` exists — then one
live smoke call per product.
