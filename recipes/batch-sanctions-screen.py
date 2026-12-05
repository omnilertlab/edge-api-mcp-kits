#!/usr/bin/env python3
"""OmniLertLab batch-sanctions-screen recipe: screen a whole watchlist
against OFAC SDN / EU sanctions in one run (Compliance only).

A genuinely different axis from the other four recipes: instead of
gating one subject or ranking rivals, this screens a LIST of names —
five live calls, no key needed on the free tier (25 req/day per IP
per product):
  per name: screen the name via /v1/sanctions/screen (threshold 0.8).

Each name is CLEAR (0 matches) or FLAG (>= 1 match at threshold 0.8),
with the top match (name, list, score) recorded. The overall verdict
is PASS only when every name is CLEAR, else FAIL with the flagged
names named in `failed_checks`. Exit code 0 on PASS, 1 on FAIL.

Demo watchlist: two sanctioned names (Vladimir Putin, Saddam Hussein)
and three clear names (Sundar Pichai, Satya Nadella, Ada Lovelace).
Measured live 2026-12-05: Putin 2 matches (top Vladimir Vladimirovich
PUTIN, score 1, OFAC-SDN), Hussein 16 matches (top Saddam Hussein
AL-TIKRITI, score 1, OFAC-SDN); the other three 0 matches. This is
the first recipe whose demo verdict is FAIL — the flag path is the
point of the recipe.

Set OMNILERT_API_KEY for a paid plan; without it the free tier is used.
No third-party dependencies: standard library only.
Base URL can be overridden for testing via COMPLIANCE_BASE.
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

# Demo watchlist, in screening order. The two sanctioned names come
# first so the flagged entries lead the report.
WATCHLIST = [
    "Vladimir Putin",
    "Saddam Hussein",
    "Sundar Pichai",
    "Satya Nadella",
    "Ada Lovelace",
]


def call(base, path, params=None):
    url = base + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={
        "Accept": "application/json",
        "User-Agent": "OmniLertLab-recipe-batch-sanctions-screen/1.0 (+https://github.com/omnilertlab/edge-api-mcp-kits)",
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
    results = []
    failed = []
    for name in WATCHLIST:
        res = call(COMPLIANCE, "/v1/sanctions/screen", {"name": name})
        data = res.get("data", {})
        match_count = data.get("matchCount", 0)
        matches = data.get("matches", [])
        top = matches[0] if matches else None
        status = "FLAG" if match_count > 0 else "CLEAR"
        if status == "FLAG":
            failed.append(
                f"{name}: {match_count} match(es), top {top['name']} "
                f"(score {top['score']})")
        results.append({
            "name": name,
            "match_count": match_count,
            "status": status,
            "top_match": ({
                "name": top["name"],
                "list": top["list"],
                "score": top["score"],
            } if top else None),
        })

    flagged = len(failed)
    result = {
        "audit": "batch sanctions screening",
        "verdict": "PASS" if not failed else "FAIL",
        "flagged": flagged,
        "cleared": len(results) - flagged,
        "failed_checks": failed,
        "results": results,
    }
    print(json.dumps(result, indent=2))
    return 0 if not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())
