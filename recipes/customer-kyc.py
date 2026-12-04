#!/usr/bin/env python3
"""OmniLertLab customer-kyc recipe: all three Edge APIs in one flow.

Runs a lightweight KYC check on a new customer in five live calls, no key
needed on the free tier (25 req/day per IP per product):
  1. screen the contact name against OFAC SDN / EU sanctions (Compliance)
  2. verify the customer's email deliverability (Domain Trust)
  3. audit the customer's domain (Domain Trust)
  4. fetch the customer's website as Markdown (Web Markdown)
  5. audit the website's AI-readiness: llms.txt, robots.txt, JSON-LD,
     Open Graph, Schema.org (Web Markdown)

Verdict is PASS only when: no sanctions match, email score >= 50,
domain score >= 50 and AI-readiness score >= 50. Everything else is a
FAIL with the failing check named in `failed_checks`.

The Markdown word count is reported but NOT gated: a homepage's length
moves with every site update, so it is informational only. The same
applies to the n8n/Make variants — their verdicts use the same four
gated checks.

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

# Demo customer: Cloudflare, Inc. (public company; contact name is a
# placeholder — the sanctions screen is run on the named contact, and
# "Alex Example" returns 0 matches against the live 25,933-entity D1).
CUSTOMER = {
    "company": "Cloudflare, Inc.",
    "contact_name": "Alex Example",
    "email": "hello@cloudflare.com",
    "domain": "cloudflare.com",
    "website": "https://www.cloudflare.com",
}


def call(base, path, params=None):
    url = base + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={
        "Accept": "application/json",
        "User-Agent": "OmniLertLab-recipe-customer-kyc/1.0 (+https://github.com/omnilertlab/edge-api-mcp-kits)",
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
    s = CUSTOMER
    screen = call(COMPLIANCE, "/v1/sanctions/screen", {"name": s["contact_name"]})
    email = call(DOMAIN_TRUST, "/v1/email/verify", {"email": s["email"]})
    domain = call(DOMAIN_TRUST, "/v1/domain/audit", {"domain": s["domain"]})
    page = call(WEB_MARKDOWN, "/v1/markdown", {"url": s["website"]})
    audit = call(WEB_MARKDOWN, "/v1/ai-audit", {"url": s["website"]})

    matches = screen.get("data", {}).get("matches", [])
    email_score = email.get("data", {}).get("deliverabilityScore",
                                         email.get("data", {}).get("score", 0))
    domain_score = domain.get("data", {}).get("score", 0)
    ai_score = audit.get("data", {}).get("score", 0)

    failed = []
    if matches:
        failed.append(f"sanctions: {len(matches)} match(es) for {s['contact_name']}")
    if email_score < 50:
        failed.append(f"email: score {email_score} < 50")
    if domain_score < 50:
        failed.append(f"domain: score {domain_score} < 50")
    if ai_score < 50:
        failed.append(f"ai-readiness: score {ai_score} < 50")

    result = {
        "customer": s["company"],
        "verdict": "PASS" if not failed else "FAIL",
        "failed_checks": failed,
        "sanctions_matches": len(matches),
        "email_score": email_score,
        "domain_score": domain_score,
        "ai_score": ai_score,
        "markdown_words": page.get("data", {}).get("wordCount"),
    }
    print(json.dumps(result, indent=2))
    return 0 if not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())
