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
