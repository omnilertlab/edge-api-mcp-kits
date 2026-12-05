// OmniLertLab batch-vat-iban-validation recipe: validate a whole list
// of supplier payment details — one EU VAT number + one IBAN per entry
// — in one run (Compliance only). Same ten checks as
// batch-vat-iban-validation.py (per entry: /v1/vat/validate via VIES,
// then /v1/iban/validate via mod-97 + format). Each entry is VALID
// (VAT valid per VIES and IBAN valid) or INVALID, with the VAT company
// name (when valid) and the IBAN failure reason (when invalid)
// recorded. The overall verdict is PASS only when every entry is
// VALID, else FAIL with the invalid entries named in `failed_checks`.
// Exit code 0 on PASS, 1 on FAIL.
// Demo list: two valid Google Ireland payment details (EUR + GBP
// accounts, same VAT IE6388047V), then three invalid ones — an
// unregistered DE VAT, a checksum-typo IBAN, and a bad FR VAT paired
// with a short IBAN — measured live 2026-12-05: valid 2, invalid 3,
// verdict FAIL. Like the sanctions batch, the demo verdict is FAIL;
// the flag path is the point.
// Note: the widely-copied Irish example IBAN IE29AIBK93104712345678
// fails mod-97 on the live endpoint, so it is NOT used here as a valid
// example — the demo uses DE/GB/FR IBANs verified valid live instead.
// Set OMNILERT_API_KEY for a paid plan; without it the free tier is used.
// Node 18+ (global fetch, no dependencies).
// Base URL can be overridden for testing via COMPLIANCE_BASE.
const COMPLIANCE =
  process.env.COMPLIANCE_BASE ??
  "https://omnilert-compliance-api.yazduniaca.workers.dev";

// Demo payment-details list, in validation order. The two valid
// entries come first so the passing entries lead the report.
const ENTRIES = [
  {
    name: "Google Ireland EUR",
    vat_number: "IE6388047V",
    iban: "DE89370400440532013000",
  },
  {
    name: "Google Ireland GBP",
    vat_number: "IE6388047V",
    iban: "GB29NWBK60161331926819",
  },
  {
    name: "Unregistered DE VAT",
    vat_number: "DE136695976",
    iban: "FR1420041010050500013M02606",
  },
  {
    name: "Checksum-typo IBAN",
    vat_number: "IE6388047V",
    iban: "DE89370400440532013001",
  },
  {
    name: "Bad VAT + short IBAN",
    vat_number: "FR40303265045",
    iban: "DE8937040044053201300",
  },
];

async function call(base, path, params = {}) {
  const url = `${base}${path}?${new URLSearchParams(params)}`;
  const headers = {
    Accept: "application/json",
    "User-Agent":
      "OmniLertLab-recipe-batch-vat-iban-validation/1.0 (+https://github.com/omnilertlab/edge-api-mcp-kits)",
  };
  const apiKey = process.env.OMNILERT_API_KEY;
  if (apiKey) headers.Authorization = `Bearer ${apiKey}`;
  // Transient transport drops happen on some egress paths — retry only
  // transport errors, never HTTP errors.
  let lastErr;
  for (const wait of [0, 3, 6, 12, 24]) {
    if (wait) await new Promise((r) => setTimeout(r, wait * 1000));
    try {
      const res = await fetch(url, { headers });
      if (!res.ok) throw new Error(`HTTP ${res.status} on ${url}`);
      return await res.json();
    } catch (e) {
      lastErr = e;
      if (e.message.startsWith("HTTP ")) throw e;
    }
  }
  throw lastErr;
}

// Normalise one /v1/* response to { valid, reason, name }.
function check(res) {
  const data = res.data ?? {};
  const valid = data.valid === true;
  let reason = data.reason ?? null;
  if (reason === null && !res.ok) {
    reason = res.error?.message ?? "request failed";
  }
  return { valid, reason, name: data.name ?? null };
}

(async () => {
  const results = [];
  const failed = [];
  for (const e of ENTRIES) {
    const vatRes = await call(COMPLIANCE, "/v1/vat/validate", {
      vatNumber: e.vat_number,
    });
    const ibanRes = await call(COMPLIANCE, "/v1/iban/validate", {
      iban: e.iban,
    });
    const vat = check(vatRes);
    const iban = check(ibanRes);
    const status = vat.valid && iban.valid ? "VALID" : "INVALID";
    if (status === "INVALID") {
      const reasons = [];
      // The VAT reason string is NOT pinned here: when VIES is slow
      // the endpoint answers "EU VIES service did not respond in time;
      // result is structural-only." instead of "VIES reports this VAT
      // number as invalid." for the same number (observed live
      // 2026-12-05 on FR40303265045) — valid=false is the stable
      // signal, the reason is not.
      if (!vat.valid) reasons.push(`vat ${e.vat_number} not valid`);
      if (!iban.valid)
        reasons.push(`iban ${e.iban} not valid (${iban.reason})`);
      failed.push(`${e.name}: ${reasons.join("; ")}`);
    }
    results.push({
      name: e.name,
      vat_number: e.vat_number,
      vat_valid: vat.valid,
      vat_company: vat.valid ? vat.name : null,
      iban: e.iban,
      iban_valid: iban.valid,
      iban_reason: iban.valid ? null : iban.reason,
      status,
    });
  }

  const invalid = failed.length;
  const result = {
    audit: "batch VAT/IBAN validation",
    verdict: failed.length === 0 ? "PASS" : "FAIL",
    valid: results.length - invalid,
    invalid,
    failed_checks: failed,
    results,
  };
  console.log(JSON.stringify(result, null, 2));
  process.exit(failed.length === 0 ? 0 : 1);
})().catch((e) => {
  console.error(e);
  process.exit(2);
});
