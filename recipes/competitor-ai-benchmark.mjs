// OmniLertLab competitor-ai-benchmark recipe: rank rival homepages by
// AI-readiness (Web Markdown + Domain Trust).
// Same nine checks as competitor-ai-benchmark.py (per site: AI-readiness
// audit + domain audit + webpage-to-Markdown). Ranking is by AI-readiness
// score descending, domain trust score descending as tie-break. The leader
// is the first ranked site. The recipe always exits 0 — a benchmark
// reports a ranking, it does not gate — and `verdict` is always "PASS"
// when the ranking was produced. Markdown word counts are reported, not
// pinned (homepage length moves with site updates).
// Set OMNILERT_API_KEY for a paid plan; without it the free tier is used.
// Node 18+ (global fetch, no dependencies).
// Base URLs can be overridden for testing via DOMAIN_TRUST_BASE /
// WEB_MARKDOWN_BASE.
const DOMAIN_TRUST =
  process.env.DOMAIN_TRUST_BASE ??
  "https://omnilert-domain-trust-api.yazduniaca.workers.dev";
const WEB_MARKDOWN =
  process.env.WEB_MARKDOWN_BASE ??
  "https://omnilert-web-markdown-api.yazduniaca.workers.dev";

// Demo set: three public CDN/security vendors.
const SITES = [
  { name: "Cloudflare", domain: "cloudflare.com", website: "https://www.cloudflare.com" },
  { name: "Akamai", domain: "akamai.com", website: "https://www.akamai.com" },
  { name: "Fastly", domain: "fastly.com", website: "https://www.fastly.com" },
];

const SIGNAL_KEYS = [
  ["llmsTxt", "llms_txt"],
  ["robotsTxt", "robots_txt"],
  ["jsonLd", "json_ld"],
  ["openGraph", "open_graph"],
  ["schemaOrg", "schema_org"],
];

async function call(base, path, params = {}) {
  const url = `${base}${path}?${new URLSearchParams(params)}`;
  const headers = { Accept: "application/json" };
  if (process.env.OMNILERT_API_KEY) {
    headers.Authorization = `Bearer ${process.env.OMNILERT_API_KEY}`;
  }
  const res = await fetch(url, { headers });
  return res.json();
}

const ranking = [];
for (const s of SITES) {
  const audit = await call(WEB_MARKDOWN, "/v1/ai-audit", { url: s.website });
  const domain = await call(DOMAIN_TRUST, "/v1/domain/audit", { domain: s.domain });
  const page = await call(WEB_MARKDOWN, "/v1/markdown", { url: s.website });

  const signalsIn = audit.data?.signals ?? {};
  const signals = {};
  for (const [camel, snake] of SIGNAL_KEYS) {
    const entry = signalsIn[camel];
    signals[snake] = typeof entry === "object" ? Boolean(entry.found) : Boolean(entry);
  }

  ranking.push({
    domain: s.domain,
    ai_score: audit.data?.score ?? 0,
    domain_score: domain.data?.score ?? 0,
    markdown_words: page.data?.wordCount,
    signals,
  });
}

// Rank: AI-readiness desc, domain trust desc as tie-break.
ranking.sort((a, b) => b.ai_score - a.ai_score || b.domain_score - a.domain_score);

const result = {
  benchmark: "competitor AI-readiness",
  verdict: "PASS",
  leader: ranking[0].domain,
  ranking,
};
console.log(JSON.stringify(result, null, 2));
process.exit(0);
