#!/usr/bin/env python3
"""OmniLertLab supplier-onboarding recipe: all three Edge APIs in one flow.

Onboards a supplier in six live calls, no key needed on the free tier
(25 req/day per IP per product):
  1. screen the contact name against OFAC SDN / EU sanctions (Compliance)
  2. validate the supplier's EU VAT number via official VIES (Compliance)
  3. validate the supplier's IBAN (Compliance)
  4. verify the supplier's contact email (Domain Trust)
  5. audit the supplier's domain (Domain Trust)
  6. fetch the supplier's homepage as Markdown + AI-readiness (Web Markdown)

Verdict is PASS only when: no sanctions match, VAT valid, IBAN valid,
email score >= 50 and domain score >= 50. Everything else is a FAIL with
the failing check named in `failed_checks`.

Set OMNILERT_API_KEY for a paid plan; without it the free tier is used.
No third-party dependencies: standard library only.
Base URLs can be overridden for testing via COMPLIANCE_BASE /
DOMAIN_TRUST_BASE / WEB_MARKDOWN_BASE.
"""
import http.client
import json
import os
import time
import urllib.error
import urllib.parse
import urllib.request

COMPLIANCE = os.environ.get(
    "COMPLIANCE_BASE",
    "https://omnilert-compliance-api.yazduniaca.workers.dev",
)
DOMAIN_TRUST = os.environ.get(
    "DOMAIN_TRUST_BASE",
    "https://omnilert-domain-trust-api.yazduniaca.workers.dev",
)
WEB_MARKDOWN = os.environ.get(
    "WEB_MARKDOWN_BASE",
    "https://omnilert-web-markdown-api.yazduniaca.workers.dev",
)

# Demo supplier: Google Ireland Limited (publicly listed VAT + domain).
SUPPLIER = {
    "company": "Google Ireland Limited",
    "contact_name": "Sundar Pichai",
    "vat_number": "IE6388047V",
    "iban": "GB29NWBK60161331926819",
    "email": "test@gmail.com",
    "domain": "google.com",
    "website": "https://example.com",
}


def call(base, path, params=None):
    url = base + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={
        "Accept": "application/json",
        "User-Agent": "OmniLertLab-recipe-supplier-onboarding/1.0 (+https://github.com/omnilertlab/edge-api-mcp-kits)",
    })
    api_key = os.environ.get("OMNILERT_API_KEY")
    if api_key:
        req.add_header("Authorization", f"Bearer {api_key}")
    # Transient transport drops (RemoteDisconnected / IncompleteRead) happen
    # on some egress paths — observed live 2026-12-04, every call succeeds
    # within a few attempts. Retry only transport errors, never HTTP errors.
    last_err = None
    for attempt, wait in enumerate([0, 3, 6, 12, 24]):
        if wait:
            time.sleep(wait)
        try:
            with urllib.request.urlopen(req, timeout=20) as resp:
                return json.load(resp)
        except (urllib.error.URLError, http.client.RemoteDisconnected,
                http.client.IncompleteRead) as e:
            last_err = e
    raise last_err


def main():
    s = SUPPLIER
    screen = call(COMPLIANCE, "/v1/sanctions/screen", {"name": s["contact_name"]})
    vat = call(COMPLIANCE, "/v1/vat/validate", {"vatNumber": s["vat_number"]})
    iban = call(COMPLIANCE, "/v1/iban/validate", {"iban": s["iban"]})
    email = call(DOMAIN_TRUST, "/v1/email/verify", {"email": s["email"]})
    domain = call(DOMAIN_TRUST, "/v1/domain/audit", {"domain": s["domain"]})
    page = call(WEB_MARKDOWN, "/v1/markdown", {"url": s["website"]})

    matches = screen.get("data", {}).get("matches", [])
    vat_valid = vat.get("data", {}).get("valid") is True
    iban_valid = iban.get("data", {}).get("valid") is True
    email_score = email.get("data", {}).get("deliverabilityScore",
                                         email.get("data", {}).get("score", 0))
    domain_score = domain.get("data", {}).get("score", 0)

    failed = []
    if matches:
        failed.append(f"sanctions: {len(matches)} match(es) for {s['contact_name']}")
    if not vat_valid:
        failed.append(f"vat: {s['vat_number']} not valid per VIES")
    if not iban_valid:
        failed.append(f"iban: {s['iban']} not valid")
    if email_score < 50:
        failed.append(f"email: score {email_score} < 50")
    if domain_score < 50:
        failed.append(f"domain: score {domain_score} < 50")

    result = {
        "supplier": s["company"],
        "verdict": "PASS" if not failed else "FAIL",
        "failed_checks": failed,
        "sanctions_matches": len(matches),
        "vat_valid": vat_valid,
        "vat_company": vat.get("data", {}).get("name"),
        "iban_valid": iban_valid,
        "email_score": email_score,
        "domain_score": domain_score,
        "markdown_words": page.get("data", {}).get("wordCount"),
    }
    print(json.dumps(result, indent=2))
    return 0 if not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())
