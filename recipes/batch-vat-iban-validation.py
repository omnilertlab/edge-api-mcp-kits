#!/usr/bin/env python3
"""OmniLertLab batch-vat-iban-validation recipe: validate a whole list
of supplier payment details — one EU VAT number + one IBAN per entry —
in one run (Compliance only).

A genuinely different axis from the batch sanctions recipe: instead of
screening names, this validates the two numbers every supplier payment
needs before money moves — ten live calls, two per entry:
  per entry: validate the VAT number via /v1/vat/validate (VIES),
             validate the IBAN via /v1/iban/validate (mod-97 + format).

Each entry is VALID (VAT valid per VIES and IBAN valid) or INVALID,
with the VAT company name (when valid) and the IBAN failure reason
(when invalid) recorded. The overall verdict is PASS only when every
entry is VALID, else FAIL with the invalid entries named in
`failed_checks`. Exit code 0 on PASS, 1 on FAIL.

Demo list: two valid Google Ireland payment details (EUR + GBP
accounts, same VAT IE6388047V), then three invalid ones — an
unregistered DE VAT, a checksum-typo IBAN, and a bad FR VAT paired
with a short IBAN. Measured live 2026-12-05: valid 2, invalid 3,
verdict FAIL. Like the sanctions batch, the demo verdict is FAIL —
the flag path is the point of the recipe.

Note: the widely-copied Irish example IBAN IE29AIBK93104712345678
fails mod-97 on the live endpoint, so it is NOT used here as a valid
example — the demo uses DE/GB/FR IBANs verified valid live instead.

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

# Demo payment-details list, in validation order. The two valid entries
# come first so the passing entries lead the report.
ENTRIES = [
    {"name": "Google Ireland EUR", "vat_number": "IE6388047V",
     "iban": "DE89370400440532013000"},
    {"name": "Google Ireland GBP", "vat_number": "IE6388047V",
     "iban": "GB29NWBK60161331926819"},
    {"name": "Unregistered DE VAT", "vat_number": "DE136695976",
     "iban": "FR1420041010050500013M02606"},
    {"name": "Checksum-typo IBAN", "vat_number": "IE6388047V",
     "iban": "DE89370400440532013001"},
    {"name": "Bad VAT + short IBAN", "vat_number": "FR40303265045",
     "iban": "DE8937040044053201300"},
]


def call(base, path, params=None):
    url = base + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={
        "Accept": "application/json",
        "User-Agent": "OmniLertLab-recipe-batch-vat-iban-validation/1.0 (+https://github.com/omnilertlab/edge-api-mcp-kits)",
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


def check(res):
    """Normalise one /v1/* response to (valid, reason, name-or-None)."""
    data = res.get("data") or {}
    valid = data.get("valid") is True
    reason = data.get("reason")
    if reason is None and not res.get("ok"):
        err = res.get("error") or {}
        reason = err.get("message", "request failed")
    return valid, reason, data.get("name")


def main():
    results = []
    failed = []
    for e in ENTRIES:
        vat_res = call(COMPLIANCE, "/v1/vat/validate",
                       {"vatNumber": e["vat_number"]})
        iban_res = call(COMPLIANCE, "/v1/iban/validate",
                        {"iban": e["iban"]})
        vat_valid, vat_reason, vat_name = check(vat_res)
        iban_valid, iban_reason, _ = check(iban_res)
        status = "VALID" if (vat_valid and iban_valid) else "INVALID"
        if status == "INVALID":
            reasons = []
            if not vat_valid:
                # The VAT reason string is NOT pinned here: when VIES is
                # slow the endpoint answers "EU VIES service did not
                # respond in time; result is structural-only." instead of
                # "VIES reports this VAT number as invalid." for the same
                # number (observed live 2026-12-05 on FR40303265045) —
                # valid=false is the stable signal, the reason is not.
                reasons.append(f"vat {e['vat_number']} not valid")
            if not iban_valid:
                reasons.append(
                    f"iban {e['iban']} not valid ({iban_reason})")
            failed.append(f"{e['name']}: " + "; ".join(reasons))
        results.append({
            "name": e["name"],
            "vat_number": e["vat_number"],
            "vat_valid": vat_valid,
            "vat_company": vat_name if vat_valid else None,
            "iban": e["iban"],
            "iban_valid": iban_valid,
            "iban_reason": iban_reason if not iban_valid else None,
            "status": status,
        })

    invalid = len(failed)
    result = {
        "audit": "batch VAT/IBAN validation",
        "verdict": "PASS" if not failed else "FAIL",
        "valid": len(results) - invalid,
        "invalid": invalid,
        "failed_checks": failed,
        "results": results,
    }
    print(json.dumps(result, indent=2))
    return 0 if not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())
