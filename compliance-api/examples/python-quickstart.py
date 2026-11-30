#!/usr/bin/env python3
"""OmniLertLab Compliance API quickstart (free tier: 25 req/day per IP).

Set OMNILERT_API_KEY for a paid plan; without it the free tier is used.
No third-party dependencies: standard library only.
"""
import json
import os
import urllib.parse
import urllib.request

BASE = "https://omnilert-compliance-api.yazduniaca.workers.dev"


def call(path, params=None):
    url = BASE + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={
        "Accept": "application/json",
        # A plain User-Agent: some egress proxies block urllib's default UA.
        "User-Agent": "OmniLertLab-quickstart/1.0 (+https://github.com/omnilertlab/edge-api-mcp-kits)",
    })
    api_key = os.environ.get("OMNILERT_API_KEY")
    if api_key:
        req.add_header("Authorization", f"Bearer {api_key}")
    with urllib.request.urlopen(req, timeout=15) as resp:
        return json.load(resp)


def main():
    print(json.dumps(call("/v1/sanctions/screen", {"name": "Vladimir Putin"}), indent=2))
    print(json.dumps(call("/v1/vat/validate", {"vatNumber": "DE136695976"}), indent=2))
    print(json.dumps(call("/v1/iban/validate", {"iban": "GB29NWBK60161331926819"}), indent=2))


if __name__ == "__main__":
    main()
