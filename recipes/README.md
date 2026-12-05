# Recipes — cross-product flows

Each recipe chains all three Edge APIs into one real workflow, in Python
(stdlib only) and Node 18+ (global fetch, no dependencies). No key needed
on the free tier: 25 requests/day per IP per product.

## Supplier onboarding

[`supplier-onboarding.py`](supplier-onboarding.py) /
[`supplier-onboarding.mjs`](supplier-onboarding.mjs) — onboard a supplier in
six live calls:

1. Screen the contact name against OFAC SDN / EU sanctions (Compliance)
2. Validate the EU VAT number via official VIES (Compliance)
3. Validate the IBAN (Compliance)
4. Verify the contact email (Domain Trust)
5. Audit the supplier's domain (Domain Trust)
6. Fetch the supplier's homepage as Markdown (Web Markdown)

Verdict is `PASS` only when there are no sanctions matches, VAT and IBAN
are valid, email score ≥ 50 and domain score ≥ 50; otherwise `FAIL` with
the failing checks named. Exit code 0 on PASS, 1 on FAIL.

```bash
python3 supplier-onboarding.py
node supplier-onboarding.mjs
```

Demo supplier is Google Ireland Limited (public VAT `IE6388047V`,
domain `google.com`). Expected output is in
[`sample-output.json`](sample-output.json) — verdict `PASS`, VAT company
`GOOGLE IRELAND LIMITED`, email score 100, domain score 75.

Set `OMNILERT_API_KEY` for a paid plan. Base URLs can be overridden for
testing via `COMPLIANCE_BASE` / `DOMAIN_TRUST_BASE` / `WEB_MARKDOWN_BASE`.

All three Python recipes retry transient transport errors (`RemoteDisconnected`
/ `IncompleteRead`, up to 5 attempts with backoff) — some egress paths
drop large responses mid-body; HTTP errors are never retried.

## Competitor AI-readiness benchmark

[`competitor-ai-benchmark.py`](competitor-ai-benchmark.py) /
[`competitor-ai-benchmark.mjs`](competitor-ai-benchmark.mjs) — rank three
rival homepages by AI-readiness in nine live calls (Web Markdown +
Domain Trust), three per site:

1. Audit the site's AI-readiness: llms.txt, robots.txt, JSON-LD,
   Open Graph, Schema.org (Web Markdown)
2. Audit the site's domain (Domain Trust)
3. Fetch the site's homepage as Markdown (Web Markdown)

The output is a ranking, not a gate: sites are ordered by AI-readiness
score descending, with domain trust score as the tie-break, and the
`leader` is the first ranked site. `verdict` is always `PASS` when the
ranking was produced; the recipe always exits 0. The Markdown word
counts are reported but not pinned — a homepage's length moves with
every site update.

```bash
python3 competitor-ai-benchmark.py
node competitor-ai-benchmark.mjs
```

Demo set is three public CDN/security vendors — Cloudflare, Akamai,
Fastly. Expected output is in
[`competitor-ai-benchmark-sample-output.json`](competitor-ai-benchmark-sample-output.json)
— leader Fastly (AI 100, domain 90), then Cloudflare (AI 100, domain
75 — the tie-break), then Akamai (AI 70, domain 80; the only one of the
three with no llms.txt).

## Competitor AI-readiness benchmark — n8n

[`competitor-ai-benchmark-n8n.json`](competitor-ai-benchmark-n8n.json) is
the same nine-call chain as an importable n8n workflow: `Webhook`
(POST `competitor-ai-benchmark`) → per site, Audit AI → Audit Domain →
Fetch Markdown (Cloudflare, Akamai, Fastly in that order) → `Rank`
(Code node, same ranking rules and tie-break as the Python/Node
recipes) → Respond to Webhook (JSON ranking). The demo sites are fixed
— unlike the other two workflows the HTTP nodes carry fixed URLs, not
webhook-body params. Import it in n8n via Workflows → Import from File;
no credentials needed on the free tier.

Verify it with `bash scripts/verify-n8n-workflows.sh` (repo root): it
asserts the 12-node linear chain, cross-checks all nine HTTP paths
against `competitor-ai-benchmark.py`, then executes the workflow's own
Rank code in Node against the nine live API responses — output must
match `competitor-ai-benchmark-sample-output.json` on all stable fields
(leader Fastly; per-site AI/domain scores and signal flags;
`markdown_words` asserted to be positive integers, not pinned).

## Competitor AI-readiness benchmark — Make

[`competitor-ai-benchmark-make.json`](competitor-ai-benchmark-make.json)
is the same nine-call chain as an importable Make scenario blueprint:
Custom Webhook (`competitor-ai-benchmark`) → nine HTTP modules (GET,
`parseResponse`) → `Rank` (Set multiple variables). Make has no Code
node and no arrays, so the ranking is nine per-site scalars
(`ai_score_<site>`, `domain_score_<site>`, `markdown_words_<site>`)
plus a `leader` variable whose nested-`if` formula implements the
(AI score, domain score) lexicographic max, and a `verdict` of `PASS`.
Per-site signal flags live only in the code recipes and n8n — Make
cannot express nested objects. Import it in Make via Scenarios →
Import Blueprint (JSON); no credentials needed on the free tier.

Verify it with `bash scripts/verify-make-workflows.sh` (repo root): it
asserts the 11-module linear chain, cross-checks all nine HTTP paths
against `competitor-ai-benchmark.py`, then evaluates the scenario's own
SetVariables formulas with a small Make-formula interpreter in Node
against the nine live API responses — output must match
`competitor-ai-benchmark-sample-output.json` on all stable fields
(leader Fastly; per-site AI/domain scores; `markdown_words` asserted
to be positive integers, not pinned). Honest limit: not imported into
a real Make account, so webhook / SetVariables runtime behaviour is
untested, same as the n8n workflow before it.

## Prospect domain audit

[`prospect-domain-audit.py`](prospect-domain-audit.py) /
[`prospect-domain-audit.mjs`](prospect-domain-audit.mjs) — qualify a
list of three prospect domains in twelve live calls (Domain Trust +
Web Markdown), four per prospect:

1. Verify the outreach email (Domain Trust)
2. Audit the prospect's domain (Domain Trust)
3. Audit the prospect's homepage AI-readiness: llms.txt, robots.txt,
   JSON-LD, Open Graph, Schema.org (Web Markdown)
4. Fetch the prospect's homepage as Markdown (Web Markdown)

A prospect is `qualified` only when email score ≥ 50, domain score ≥
50 and AI-readiness score ≥ 50. The output ranks the prospects by
AI-readiness score descending, with domain trust score as the
tie-break, and the `leader` is the first ranked prospect. The overall
verdict is `PASS` only when every prospect qualifies; otherwise `FAIL`
with the failing prospect + check named in `failed_checks`. The
Markdown word counts are reported but not pinned — a homepage's length
moves with every site update.

```bash
python3 prospect-domain-audit.py
node prospect-domain-audit.mjs
```

Demo set is three public SaaS vendors — Stripe, Shopify, Zoom.
Expected output is in
[`prospect-domain-audit-sample-output.json`](prospect-domain-audit-sample-output.json)
— leader Stripe (email 85, domain 90, AI 100), then Shopify (85/90/80;
the only one of the three with no JSON-LD), then Zoom (85/90/70; the
only one with no llms.txt). All three qualify, verdict `PASS`.

## Prospect domain audit — n8n

[`prospect-domain-audit-n8n.json`](prospect-domain-audit-n8n.json) is
the same twelve-call chain as an importable n8n workflow: `Webhook`
(POST `prospect-domain-audit`) → per prospect, Verify Email → Audit
Domain → Audit AI → Fetch Markdown (Stripe, Shopify, Zoom in that
order) → `Qualify` (Code node, same qualification rules, 50/50/50
score thresholds, ranking and tie-break as the Python/Node recipes,
including the `deliverabilityScore` fallback) → Respond to Webhook
(JSON qualification). The demo prospects are fixed — unlike the
supplier/customer workflows the HTTP nodes carry fixed URLs, not
webhook-body params. Import it in n8n via Workflows → Import from File;
no credentials needed on the free tier.

Verify it with `bash scripts/verify-n8n-workflows.sh` (repo root): it
asserts the 15-node linear chain, cross-checks all twelve HTTP paths
against `prospect-domain-audit.py`, then executes the workflow's own
Qualify code in Node against the twelve live API responses — output
must match `prospect-domain-audit-sample-output.json` on all stable
fields (leader Stripe; per-prospect email/domain/AI scores, qualified
flags and signal flags; `markdown_words` asserted to be positive
integers, not pinned).

## Prospect domain audit — Make

[`prospect-domain-audit-make.json`](prospect-domain-audit-make.json)
is the same twelve-call chain as an importable Make scenario blueprint:
Custom Webhook (`prospect-domain-audit`) → twelve HTTP modules (GET,
`parseResponse`) → `Qualify` (Set multiple variables). Make has no Code
node and no arrays, so the qualification is fifteen per-prospect
scalars (`email_score_<prospect>`, `domain_score_<prospect>`,
`ai_score_<prospect>`, `markdown_words_<prospect>`) plus three
`qualified_<prospect>` booleans (each an `and()` of its three 50
thresholds, with the `deliverabilityScore` fallback), a `leader`
variable whose nested-`if` formula implements the (AI score, domain
score) lexicographic max, and a `verdict` of `PASS`/`FAIL`. Per-prospect
signal flags live only in the code recipes and n8n — Make cannot
express nested objects. Import it in Make via Scenarios → Import
Blueprint (JSON); no credentials needed on the free tier.

Verify it with `bash scripts/verify-make-workflows.sh` (repo root): it
asserts the 14-module linear chain, cross-checks all twelve HTTP paths
against `prospect-domain-audit.py`, then evaluates the scenario's own
SetVariables formulas with a small Make-formula interpreter in Node
against the twelve live API responses — output must match
`prospect-domain-audit-sample-output.json` on all stable fields
(leader Stripe; per-prospect email/domain/AI scores and qualified
flags; `markdown_words` asserted to be positive integers, not pinned).
Honest limit: not imported into a real Make account, so webhook /
SetVariables runtime behaviour is untested, same as the n8n workflow
before it.

## Batch sanctions screening

[`batch-sanctions-screen.py`](batch-sanctions-screen.py) /
[`batch-sanctions-screen.mjs`](batch-sanctions-screen.mjs) — screen a
whole watchlist of names against OFAC SDN / EU sanctions in five live
calls (Compliance only), one per name:

1. Screen each name via `/v1/sanctions/screen` (threshold 0.8)

Each name is `CLEAR` (0 matches) or `FLAG` (≥ 1 match), with the top
match (name, list, score) recorded. The overall verdict is `PASS`
only when every name is `CLEAR`; otherwise `FAIL` with the flagged
names named in `failed_checks`. Exit code 0 on PASS, 1 on FAIL.

```bash
python3 batch-sanctions-screen.py
node batch-sanctions-screen.mjs
```

Demo watchlist is five names — Vladimir Putin, Saddam Hussein, Sundar
Pichai, Satya Nadella, Ada Lovelace. Expected output is in
[`batch-sanctions-screen-sample-output.json`](batch-sanctions-screen-sample-output.json)
— Putin 2 matches (top Vladimir Vladimirovich PUTIN, score 1,
OFAC-SDN), Hussein 16 matches (top Saddam Hussein AL-TIKRITI, score 1,
OFAC-SDN), the other three 0 matches; flagged 2, cleared 3, verdict
`FAIL`. This is the first recipe whose demo verdict is `FAIL` — the
flag path is the point of the recipe.

## Batch sanctions screening — n8n

[`batch-sanctions-screen-n8n.json`](batch-sanctions-screen-n8n.json) is
the same five-call chain as an importable n8n workflow: `Webhook`
(POST `batch-sanctions-screen`) → Screen Putin → Screen Hussein →
Screen Pichai → Screen Nadella → Screen Lovelace → `Verdict` (Code
node, same FLAG/CLEAR rules as the Python/Node recipes) → Respond to
Webhook (JSON screening). The demo watchlist is fixed — unlike the
supplier/customer workflows the HTTP nodes carry fixed URLs, not
webhook-body params. Import it in n8n via Workflows → Import from File;
no credentials needed on the free tier.

Verify it with `bash scripts/verify-n8n-workflows.sh` (repo root): it
asserts the 8-node linear chain, cross-checks all five HTTP paths
against `batch-sanctions-screen.py`, then executes the workflow's own
Verdict code in Node against the five live API responses — output must
match `batch-sanctions-screen-sample-output.json` on all stable fields
(verdict `FAIL`, flagged 2, cleared 3; per-name match counts, statuses
and top matches).

## Batch sanctions screening — Make

[`batch-sanctions-screen-make.json`](batch-sanctions-screen-make.json)
is the same five-call chain as an importable Make scenario blueprint:
Custom Webhook (`batch-sanctions-screen`) → five HTTP modules (GET,
`parseResponse`) → `Verdict` (Set multiple variables). Make has no Code
node and no arrays, so the screening is ten per-name scalars
(`match_count_<name>`, `status_<name>` — `FLAG` when the matches array
is non-empty, else `CLEAR`) plus a `verdict` of `PASS`/`FAIL` (an `and()`
of all five match counts being 0). The top-match objects and the
`failed_checks` list live only in the code recipes and n8n — Make
cannot express nested objects. Import it in Make via Scenarios → Import
Blueprint (JSON); no credentials needed on the free tier.

Verify it with `bash scripts/verify-make-workflows.sh` (repo root): it
asserts the 7-module linear chain, cross-checks all five HTTP paths
against `batch-sanctions-screen.py`, then evaluates the scenario's own
SetVariables formulas with a small Make-formula interpreter in Node
against the five live API responses — output must match
`batch-sanctions-screen-sample-output.json` on all stable fields
(verdict `FAIL`; per-name match counts and statuses). Honest limit:
not imported into a real Make account, so webhook / SetVariables
runtime behaviour is untested, same as the n8n workflow before it.

## Batch VAT/IBAN validation

[`batch-vat-iban-validation.py`](batch-vat-iban-validation.py) /
[`batch-vat-iban-validation.mjs`](batch-vat-iban-validation.mjs) —
validate a whole list of supplier payment details — one EU VAT number
+ one IBAN per entry — in ten live calls (Compliance only), two per
entry:

1. Validate the VAT number via `/v1/vat/validate` (VIES)
2. Validate the IBAN via `/v1/iban/validate` (mod-97 + format)

Each entry is `VALID` (VAT valid per VIES and IBAN valid) or
`INVALID`, with the VAT company name (when valid) and the IBAN
failure reason (when invalid) recorded. The overall verdict is `PASS`
only when every entry is `VALID`; otherwise `FAIL` with the invalid
entries named in `failed_checks`. Exit code 0 on PASS, 1 on FAIL.

```bash
python3 batch-vat-iban-validation.py
node batch-vat-iban-validation.mjs
```

Demo list is five payment details — two valid Google Ireland entries
(EUR + GBP accounts, same VAT `IE6388047V`) and three invalid ones
(an unregistered DE VAT, a checksum-typo IBAN, a bad FR VAT paired
with a short IBAN). Expected output is in
[`batch-vat-iban-validation-sample-output.json`](batch-vat-iban-validation-sample-output.json)
— valid 2, invalid 3, verdict `FAIL`. Like the sanctions batch, the
demo verdict is `FAIL` — the flag path is the point of the recipe.

Two honest details baked into the recipe: the widely-copied Irish
example IBAN `IE29AIBK93104712345678` fails mod-97 on the live
endpoint, so it is not used as a valid example (the demo uses DE/GB/FR
IBANs verified valid live instead). And the VAT failure reason is
deliberately not pinned in `failed_checks` — when VIES is slow the
endpoint answers "EU VIES service did not respond in time; result is
structural-only." instead of "VIES reports this VAT number as
invalid." for the same number (observed live 2026-12-05 on
`FR40303265045`); `valid=false` is the stable signal, the reason is
not. IBAN reasons are Worker-generated (checksum / length) and are
pinned.

## Batch VAT/IBAN validation — n8n

[`batch-vat-iban-validation-n8n.json`](batch-vat-iban-validation-n8n.json)
is the same ten-call chain as an importable n8n workflow: `Webhook`
(POST `batch-vat-iban-validation`) → VAT EUR → IBAN EUR → VAT GBP →
IBAN GBP → VAT DE → IBAN DE → VAT Typo → IBAN Typo → VAT Short →
IBAN Short → `Verdict` (Code node, same VALID/INVALID rules as the
Python/Node recipes) → Respond to Webhook (JSON validation). The demo
list is fixed — unlike the supplier/customer workflows the HTTP nodes
carry fixed URLs, not webhook-body params. Import it in n8n via
Workflows → Import from File; no credentials needed on the free tier.

Verify it with `bash scripts/verify-n8n-workflows.sh` (repo root): it
asserts the 13-node linear chain, cross-checks all ten HTTP paths
against `batch-vat-iban-validation.py`, then executes the workflow's
own Verdict code in Node against the ten live API responses — output
must match `batch-vat-iban-validation-sample-output.json` on all
stable fields (verdict `FAIL`, valid 2, invalid 3; per-entry VAT/IBAN
validity, company names, IBAN reasons and statuses).

## Batch VAT/IBAN validation — Make

[`batch-vat-iban-validation-make.json`](batch-vat-iban-validation-make.json)
is the same ten-call chain as an importable Make scenario blueprint:
Custom Webhook (`batch-vat-iban-validation`) → ten HTTP modules (GET,
`parseResponse`) → `Verdict` (Set multiple variables). Make has no
Code node and no arrays, so the validation is fifteen per-entry
scalars (`vat_valid_<entry>`, `iban_valid_<entry>`,
`status_<entry>` — `VALID` only when both numbers are valid, else
`INVALID`) plus a `verdict` of `PASS`/`FAIL` (an `and()` of all ten
`data.valid` flags). The VAT company names, IBAN reason strings and
the `failed_checks` list live only in the code recipes and n8n — Make
cannot express nested objects. Import it in Make via Scenarios →
Import Blueprint (JSON); no credentials needed on the free tier.

Verify it with `bash scripts/verify-make-workflows.sh` (repo root): it
asserts the 12-module linear chain, cross-checks all ten HTTP paths
against `batch-vat-iban-validation.py`, then evaluates the scenario's
own SetVariables formulas with a small Make-formula interpreter in
Node against the ten live API responses — output must match
`batch-vat-iban-validation-sample-output.json` on all stable fields
(verdict `FAIL`; per-entry VAT/IBAN validity and statuses). Honest
limit: not imported into a real Make account, so webhook /
SetVariables runtime behaviour is untested, same as the n8n workflow
before it.

## Customer KYC

[`customer-kyc.py`](customer-kyc.py) /
[`customer-kyc.mjs`](customer-kyc.mjs) — run a lightweight KYC check on a
new customer in five live calls:

1. Screen the contact name against OFAC SDN / EU sanctions (Compliance)
2. Verify the customer's email deliverability (Domain Trust)
3. Audit the customer's domain (Domain Trust)
4. Fetch the customer's website as Markdown (Web Markdown)
5. Audit the website's AI-readiness: llms.txt, robots.txt, JSON-LD,
   Open Graph, Schema.org (Web Markdown)

Verdict is `PASS` only when there are no sanctions matches, email score
≥ 50, domain score ≥ 50 and AI-readiness score ≥ 50; otherwise `FAIL`
with the failing checks named. Exit code 0 on PASS, 1 on FAIL. The
Markdown word count is reported but not gated — a homepage's length
moves with every site update.

```bash
python3 customer-kyc.py
node customer-kyc.mjs
```

Demo customer is Cloudflare, Inc. (public company; the contact name is a
placeholder — `Alex Example` returns 0 sanctions matches). Expected
output is in [`customer-kyc-sample-output.json`](customer-kyc-sample-output.json)
— verdict `PASS`, email score 85, domain score 75, AI-readiness 100.

## Customer KYC — n8n

[`customer-kyc-n8n.json`](customer-kyc-n8n.json) is the same five-call
chain as an importable n8n workflow: `Webhook` (POST `customer-kyc`,
body fields `contact_name`, `email`, `domain`, `website` — demo-customer
defaults when omitted) → Screen Sanctions → Verify Email → Audit Domain
→ Fetch Markdown → Audit AI Readiness → `Verdict` (Code node, same
PASS/FAIL rules and 50/50/50 score thresholds as the Python/Node
recipes, including the `deliverabilityScore` fallback) → Respond to
Webhook (JSON verdict). Import it in n8n via Workflows → Import from
File; no credentials needed on the free tier.

Verify it with `bash scripts/verify-n8n-workflows.sh` (repo root): it
asserts the 8-node linear chain, cross-checks all five HTTP paths
against `customer-kyc.py`, then executes the workflow's own Verdict code
in Node against the five live API responses — output must match
`customer-kyc-sample-output.json` on all stable fields (verdict `PASS`;
`markdown_words` asserted to be a positive integer, not pinned).

## Customer KYC — Make

[`customer-kyc-make.json`](customer-kyc-make.json) is the same five-call
chain as an importable Make scenario blueprint: Custom Webhook
(`customer-kyc`, body fields `contact_name`, `email`, `domain`,
`website` — demo-customer defaults when omitted) → five HTTP modules
(GET, `parseResponse`) → `Verdict` (Set multiple variables, same
PASS/FAIL rules and 50/50/50 score thresholds as the Python/Node recipes,
including the `deliverabilityScore` fallback). Make has no Code node, so
the verdict is six scalar variables (`verdict`, `sanctions_matches`,
`email_score`, `domain_score`, `ai_score`, `markdown_words`) instead of
the n8n Code node's `failed_checks` list — derive the failing checks
from the scalars. Import it in Make via Scenarios → Import Blueprint
(JSON); no credentials needed on the free tier.

Verify it with `bash scripts/verify-make-workflows.sh` (repo root): it
asserts the 7-module linear chain, cross-checks all five HTTP paths
against `customer-kyc.py`, then evaluates the scenario's own Verdict
formulas with a small Make-formula interpreter in Node against the five
live API responses — output must match
`customer-kyc-sample-output.json` on all stable fields (verdict `PASS`).
Honest limit: not imported into a real Make account, so webhook /
SetVariables runtime behaviour is untested, same as the n8n workflow
before it.

## Supplier onboarding — n8n

[`supplier-onboarding-n8n.json`](supplier-onboarding-n8n.json) is the same
six-call chain as an importable n8n workflow: `Webhook` (POST
`supplier-onboarding`, body fields `contact_name`, `vat_number`, `iban`,
`email`, `domain`, `website` — demo-supplier defaults when omitted) →
Screen Sanctions → Validate VAT → Validate IBAN → Verify Email →
Audit Domain → Fetch Markdown → `Verdict` (Code node, same PASS/FAIL
rules and 50/50 score thresholds as the Python/Node recipes, including
the `deliverabilityScore` fallback) → Respond to Webhook (JSON verdict).
Import it in n8n via Workflows → Import from File; no credentials needed
on the free tier.

Verify it with `bash scripts/verify-n8n-workflows.sh` (repo root): it
asserts the 9-node linear chain, cross-checks all six HTTP paths against
`supplier-onboarding.py`, then executes the workflow's own Verdict code
in Node against the six live API responses — output must match
`sample-output.json` on all shared fields (verdict `PASS`).

## Supplier onboarding — Make

[`supplier-onboarding-make.json`](supplier-onboarding-make.json) is the same
six-call chain as an importable Make scenario blueprint: Custom Webhook
(`supplier-onboarding`, body fields `contact_name`, `vat_number`, `iban`,
`email`, `domain`, `website` — demo-supplier defaults when omitted) → six
HTTP modules (GET, `parseResponse`) → `Verdict` (Set multiple variables,
same PASS/FAIL rules and 50/50 score thresholds as the Python/Node recipes,
including the `deliverabilityScore` fallback). Make has no Code node, so the
verdict is eight scalar variables (`verdict`, `sanctions_matches`,
`vat_valid`, `vat_company`, `iban_valid`, `email_score`, `domain_score`,
`markdown_words`) instead of the n8n Code node's `failed_checks` list —
derive the failing checks from the scalars. Import it in Make via
Scenarios → Import Blueprint (JSON); no credentials needed on the free tier.

Verify it with `bash scripts/verify-make-workflows.sh` (repo root): it
asserts the 8-module linear chain, cross-checks all six HTTP paths against
`supplier-onboarding.py`, then evaluates the scenario's own Verdict formulas
with a small Make-formula interpreter in Node against the six live API
responses — output must match `sample-output.json` on all shared fields
(verdict `PASS`). Honest limit: not imported into a real Make account, so
webhook / SetVariables runtime behaviour is untested, same as the n8n
workflow before it.
