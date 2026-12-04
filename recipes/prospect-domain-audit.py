#!/usr/bin/env python3
"""OmniLertLab prospect-domain-audit recipe: batch-qualify a list of
prospect domains (Domain Trust + Web Markdown).

A genuinely different axis from the other three recipes: instead of
gating one subject or ranking rivals, this qualifies a whole prospect
list in one run — twelve live calls, no key needed on the free tier
(25 req/day per IP per product):
  per prospect: verify the outreach email + audit the domain +
  audit AI-readiness + fetch the homepage as Markdown.

A prospect is `qualified` only when email >= 50, domain >= 50 and
AI-readiness >= 50. The ranking is by AI-readiness score descending,
domain trust descending as tie-break; the leader is the first ranked
prospect. The overall verdict is PASS only when every prospect
qualifies, else FAIL with the failing prospect + check named in
`failed_checks`.

The Markdown word counts are reported but NOT pinned in the sample
output: a homepage's length moves with every site update, so they are
informational only. The same applies to the n8n/Make variants.

Demo set: three public SaaS vendors — Stripe, Shopify, Zoom.
Measured live 2026-12-04: Stripe 85/90/100, Shopify 85/90/80,
Zoom 85/90/70 (Zoom is the only one of the three with no llms.txt;
Shopify is the only one with no JSON-LD).

Set OMNILERT_API_KEY for a paid plan; without it the free tier is used.
No third-party dependencies: standard library only.
Base URLs can be overridden for testing via DOMAIN_TRUST_BASE /
WEB_MARKDOWN_BASE.
"""
import http.client
import json
import os
import time
import urllib.error
import urllib.parse
import urllib.request

DOMAIN_TRUST = os.environ.get(
    "DOMAIN_TRUST_BASE",
    "https://omnilert-domain-trust-api.yazduniaca.workers.dev",
)
WEB_MARKDOWN = os.environ.get(
    "WEB_MARKDOWN_BASE",
    "https://omnilert-web-markdown-api.yazduniaca.workers.dev",
)

# Demo set: three public SaaS vendors. `domain` is the audited domain,
# `website` is the audited homepage, `email` is the outreach address.
PROSPECTS = [
    {"name": "Stripe", "domain": "stripe.com",
     "website": "https://www.stripe.com", "email": "hello@stripe.com"},
    {"name": "Shopify", "domain": "shopify.com",
     "website": "https://www.shopify.com", "email": "hello@shopify.com"},
    {"name": "Zoom", "domain": "zoom.us",
     "website": "https://www.zoom.us", "email": "hello@zoom.us"},
]

SIGNAL_KEYS = [
    ("llmsTxt", "llms_txt"),
    ("robotsTxt", "robots_txt"),
    ("jsonLd", "json_ld"),
    ("openGraph", "open_graph"),
    ("schemaOrg", "schema_org"),
]


def call(base, path, params=None):
    url = base + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={
        "Accept": "application/json",
        "User-Agent": "OmniLertLab-recipe-prospect-domain-audit/1.0 (+https://github.com/omnilertlab/edge-api-mcp-kits)",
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
    prospects = []
    failed = []
    for p in PROSPECTS:
        email = call(DOMAIN_TRUST, "/v1/email/verify",
                     {"email": p["email"]})
        domain = call(DOMAIN_TRUST, "/v1/domain/audit",
                      {"domain": p["domain"]})
        audit = call(WEB_MARKDOWN, "/v1/ai-audit", {"url": p["website"]})
        page = call(WEB_MARKDOWN, "/v1/markdown", {"url": p["website"]})

        email_score = email.get("data", {}).get(
            "deliverabilityScore", email.get("data", {}).get("score", 0))
        domain_score = domain.get("data", {}).get("score", 0)
        ai_score = audit.get("data", {}).get("score", 0)

        signals_in = audit.get("data", {}).get("signals", {})
        signals = {}
        for camel, snake in SIGNAL_KEYS:
            entry = signals_in.get(camel, {})
            signals[snake] = entry.get("found", False) if isinstance(
                entry, dict) else bool(entry)

        qualified = email_score >= 50 and domain_score >= 50 \
            and ai_score >= 50
        if email_score < 50:
            failed.append(f"{p['domain']}: email score "
                          f"{email_score} < 50")
        if domain_score < 50:
            failed.append(f"{p['domain']}: domain score "
                          f"{domain_score} < 50")
        if ai_score < 50:
            failed.append(f"{p['domain']}: ai-readiness score "
                          f"{ai_score} < 50")

        prospects.append({
            "domain": p["domain"],
            "email_score": email_score,
            "domain_score": domain_score,
            "ai_score": ai_score,
            "qualified": qualified,
            "markdown_words": page.get("data", {}).get("wordCount"),
            "signals": signals,
        })

    # Rank: AI-readiness desc, domain trust desc as tie-break.
    prospects.sort(key=lambda r: (-r["ai_score"], -r["domain_score"]))

    result = {
        "audit": "prospect domain qualification",
        "verdict": "PASS" if not failed else "FAIL",
        "leader": prospects[0]["domain"],
        "failed_checks": failed,
        "prospects": prospects,
    }
    print(json.dumps(result, indent=2))
    return 0 if not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())
