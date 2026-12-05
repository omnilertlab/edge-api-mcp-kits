// OmniLertLab batch-sanctions-screen recipe: screen a whole watchlist
// against OFAC SDN / EU sanctions in one run (Compliance only).
// Same five checks as batch-sanctions-screen.py (per name: screen the
// name via /v1/sanctions/screen at threshold 0.8). Each name is CLEAR
// (0 matches) or FLAG (>= 1 match), with the top match (name, list,
// score) recorded. The overall verdict is PASS only when every name is
// CLEAR, else FAIL with the flagged names named in `failed_checks`.
// Exit code 0 on PASS, 1 on FAIL.
// Demo watchlist: Vladimir Putin (2 matches, top score 1), Saddam
// Hussein (16 matches, top score 1), Sundar Pichai, Satya Nadella and
// Ada Lovelace (0 matches each) — measured live 2026-12-05. This is the
// first recipe whose demo verdict is FAIL; the flag path is the point.
// Set OMNILERT_API_KEY for a paid plan; without it the free tier is used.
// Node 18+ (global fetch, no dependencies).
// Base URL can be overridden for testing via COMPLIANCE_BASE.
const COMPLIANCE =
  process.env.COMPLIANCE_BASE ??
  "https://omnilert-compliance-api.yazduniaca.workers.dev";

// Demo watchlist, in screening order. The two sanctioned names come
// first so the flagged entries lead the report.
const WATCHLIST = [
  "Vladimir Putin",
  "Saddam Hussein",
  "Sundar Pichai",
  "Satya Nadella",
  "Ada Lovelace",
];

async function call(base, path, params = {}) {
  const url = `${base}${path}?${new URLSearchParams(params)}`;
  const headers = {
    Accept: "application/json",
    "User-Agent":
      "OmniLertLab-recipe-batch-sanctions-screen/1.0 (+https://github.com/omnilertlab/edge-api-mcp-kits)",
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

(async () => {
  const results = [];
  const failed = [];
  for (const name of WATCHLIST) {
    const res = await call(COMPLIANCE, "/v1/sanctions/screen", { name });
    const data = res.data ?? {};
    const matchCount = data.matchCount ?? 0;
    const top = (data.matches ?? [])[0] ?? null;
    const status = matchCount > 0 ? "FLAG" : "CLEAR";
    if (status === "FLAG") {
      failed.push(
        `${name}: ${matchCount} match(es), top ${top.name} (score ${top.score})`
      );
    }
    results.push({
      name,
      match_count: matchCount,
      status,
      top_match: top
        ? { name: top.name, list: top.list, score: top.score }
        : null,
    });
  }

  const flagged = failed.length;
  const result = {
    audit: "batch sanctions screening",
    verdict: failed.length === 0 ? "PASS" : "FAIL",
    flagged,
    cleared: results.length - flagged,
    failed_checks: failed,
    results,
  };
  console.log(JSON.stringify(result, null, 2));
  process.exit(failed.length === 0 ? 0 : 1);
})().catch((e) => {
  console.error(e);
  process.exit(2);
});
