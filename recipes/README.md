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

Both Python recipes retry transient transport errors (`RemoteDisconnected`
/ `IncompleteRead`, up to 5 attempts with backoff) — some egress paths
drop large responses mid-body; HTTP errors are never retried.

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
