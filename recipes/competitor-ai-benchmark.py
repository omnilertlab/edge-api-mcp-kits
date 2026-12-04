#!/usr/bin/env python3
"""OmniLertLab competitor-ai-benchmark recipe: rank rival homepages by
AI-readiness (Web Markdown + Domain Trust).

A genuinely different axis from the other two recipes: instead of gating
one subject PASS/FAIL, this benchmarks three competitor homepages side by
side and ranks them. Nine live calls, no key needed on the free tier
(25 req/day per IP per product):
  per site: AI-readiness audit + domain audit + webpage-to-Markdown.

Ranking is by AI-readiness score descending; an AI-score tie is broken by
domain trust score descending (Fastly leads Cloudflare on 90 vs 75 at
equal AI 100 in the demo run). The leader is the first ranked site.
The recipe always exits 0 — a benchmark reports a ranking, it does not
gate — and `verdict` is always "PASS" when the ranking was produced.

The Markdown word counts are reported but NOT pinned in the sample
output: a homepage's length moves with every site update, so they are
informational only. The same applies to the n8n/Make variants.

Demo set: three public CDN/security vendors — Cloudflare, Akamai, Fastly.
Measured live 2026-12-04: Fastly 100/90, Cloudflare 100/75, Akamai 70/80
(Akamai is the only one of the three with no llms.txt).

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

# Demo set: three public CDN/security vendors. `domain` is the audited
# domain; `website` is the audited homepage.
SITES = [
    {"name": "Cloudflare", "domain": "cloudflare.com",
     "website": "https://www.cloudflare.com"},
    {"name": "Akamai", "domain": "akamai.com",
     "website": "https://www.akamai.com"},
    {"name": "Fastly", "domain": "fastly.com",
     "website": "https://www.fastly.com"},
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
        "User-Agent": "OmniLertLab-recipe-competitor-ai-benchmark/1.0 (+https://github.com/omnilertlab/edge-api-mcp-kits)",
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
    ranking = []
    for s in SITES:
        audit = call(WEB_MARKDOWN, "/v1/ai-audit", {"url": s["website"]})
        domain = call(DOMAIN_TRUST, "/v1/domain/audit",
                      {"domain": s["domain"]})
        page = call(WEB_MARKDOWN, "/v1/markdown", {"url": s["website"]})

        signals_in = audit.get("data", {}).get("signals", {})
        signals = {}
        for camel, snake in SIGNAL_KEYS:
            entry = signals_in.get(camel, {})
            signals[snake] = entry.get("found", False) if isinstance(
                entry, dict) else bool(entry)

        ranking.append({
            "domain": s["domain"],
            "ai_score": audit.get("data", {}).get("score", 0),
            "domain_score": domain.get("data", {}).get("score", 0),
            "markdown_words": page.get("data", {}).get("wordCount"),
            "signals": signals,
        })

    # Rank: AI-readiness desc, domain trust desc as tie-break.
    ranking.sort(key=lambda r: (-r["ai_score"], -r["domain_score"]))

    result = {
        "benchmark": "competitor AI-readiness",
        "verdict": "PASS",
        "leader": ranking[0]["domain"],
        "ranking": ranking,
    }
    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
