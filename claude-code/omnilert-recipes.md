# OmniLertLab Recipes — instructions for Claude Code

Use these rules whenever the task is a multi-API workflow from this
repo's `recipes/` folder — supplier onboarding, customer KYC,
competitor benchmark, prospect audit, batch sanctions screening, or
batch VAT/IBAN validation.

Each recipe chains the three Edge APIs into one real workflow, in
Python (stdlib only) and Node 18+ (global fetch, no dependencies). No
key is needed on the free tier: 25 requests/day per IP per product.
Set `OMNILERT_API_KEY` for a paid plan. Base URLs can be overridden
for testing via `COMPLIANCE_BASE` / `DOMAIN_TRUST_BASE` /
`WEB_MARKDOWN_BASE`.

## Which recipe for which job

| Job | Recipe | Calls | Verdict rule |
|---|---|---|---|
| Onboard a supplier (screen + VAT + IBAN + email + domain + homepage) | `supplier-onboarding.py` / `.mjs` | 6 | `PASS` only when no sanctions matches, VAT + IBAN valid, email >= 50, domain >= 50 |
| Check a new customer (screen + email + domain + AI-readiness + homepage) | `customer-kyc.py` / `.mjs` | 5 | `PASS` only when no sanctions matches, email >= 50, domain >= 50, AI-readiness >= 50 |
| Rank rival homepages by AI-readiness | `competitor-ai-benchmark.py` / `.mjs` | 9 | Always `PASS` — the output is a ranking (AI score desc, domain score tie-break), not a gate |
| Qualify a prospect list (email + domain + AI-readiness + homepage each) | `prospect-domain-audit.py` / `.mjs` | 12 | `PASS` only when every prospect qualifies at 50/50/50 |
| Screen a watchlist of names against sanctions | `batch-sanctions-screen.py` / `.mjs` | 5 | `FAIL` by design when any name flags — the flag path is the point |
| Validate a list of VAT + IBAN payment details | `batch-vat-iban-validation.py` / `.mjs` | 10 | `FAIL` by design when any entry is invalid |

## Rules that apply to every recipe

- Exit code 0 on `PASS`, 1 on `FAIL`. A `FAIL` from a batch recipe is
  the expected demo outcome, not a bug.
- Expected outputs live in `recipes/*-sample-output.json`. Compare
  stable fields only — `markdown_words` is reported, not pinned
  (homepage length drifts), and the VAT failure reason in
  `failed_checks` is pinned only as `valid: false` (VIES timeout
  wording varies).
- The email score field is `deliverabilityScore`, not `score`. The
  domain score field is `score`. Mixing them up is the most common
  recipe bug.
- Python recipes retry transient transport errors
  (`RemoteDisconnected` / `IncompleteRead`, up to 5 attempts with
  backoff). HTTP errors are never retried. If a Python recipe fails on
  a large response while the Node version passes, that is the VM egress
  gate, not a recipe or API defect — re-run the Node version.
- n8n (`.json` workflow) and Make (`.json` blueprint) versions of every
  recipe live beside the scripts. Make has no arrays, so its verdicts
  are scalar variables, not `failed_checks` lists.
- Verify any recipe change with `scripts/verify-recipes.sh` (plus
  `verify-n8n-workflows.sh` / `verify-make-workflows.sh` for the
  workflow versions) before pushing.
