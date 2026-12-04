// OmniLertLab prospect-domain-audit recipe: batch-qualify a list of
// prospect domains (Domain Trust + Web Markdown).
// Same twelve checks as prospect-domain-audit.py (per prospect: verify
// the outreach email + audit the domain + audit AI-readiness + fetch
// the homepage as Markdown). A prospect is `qualified` only when
// email >= 50, domain >= 50 and AI-readiness >= 50. Ranking is by
// AI-readiness score descending, domain trust score descending as
// tie-break; the leader is the first ranked prospect. The overall
// verdict is PASS only when every prospect qualifies, else FAIL with
// the failing prospect + check named in `failed_checks`. Markdown word
// counts are reported, not pinned (homepage length moves with site
// updates).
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

// Demo set: three public SaaS vendors.
const PROSPECTS = [
  { name: "Stripe", domain: "stripe.com", website: "https://www.stripe.com", email: "hello@stripe.com" },
  { name: "Shopify", domain: "shopify.com", website: "https://www.shopify.com", email: "hello@shopify.com" },
  { name: "Zoom", domain: "zoom.us", website: "https://www.zoom.us", email: "hello@zoom.us" },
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

const prospects = [];
const failed = [];
for (const p of PROSPECTS) {
  const email = await call(DOMAIN_TRUST, "/v1/email/verify", { email: p.email });
  const domain = await call(DOMAIN_TRUST, "/v1/domain/audit", { domain: p.domain });
  const audit = await call(WEB_MARKDOWN, "/v1/ai-audit", { url: p.website });
  const page = await call(WEB_MARKDOWN, "/v1/markdown", { url: p.website });

  const emailScore = email.data?.deliverabilityScore ?? email.data?.score ?? 0;
  const domainScore = domain.data?.score ?? 0;
  const aiScore = audit.data?.score ?? 0;

  const signalsIn = audit.data?.signals ?? {};
  const signals = {};
  for (const [camel, snake] of SIGNAL_KEYS) {
    const entry = signalsIn[camel];
    signals[snake] = typeof entry === "object" ? Boolean(entry.found) : Boolean(entry);
  }

  const qualified = emailScore >= 50 && domainScore >= 50 && aiScore >= 50;
  if (emailScore < 50) failed.push(`${p.domain}: email score ${emailScore} < 50`);
  if (domainScore < 50) failed.push(`${p.domain}: domain score ${domainScore} < 50`);
  if (aiScore < 50) failed.push(`${p.domain}: ai-readiness score ${aiScore} < 50`);

  prospects.push({
    domain: p.domain,
    email_score: emailScore,
    domain_score: domainScore,
    ai_score: aiScore,
    qualified,
    markdown_words: page.data?.wordCount,
    signals,
  });
}

// Rank: AI-readiness desc, domain trust desc as tie-break.
prospects.sort((a, b) => b.ai_score - a.ai_score || b.domain_score - a.domain_score);

const result = {
  audit: "prospect domain qualification",
  verdict: failed.length === 0 ? "PASS" : "FAIL",
  leader: prospects[0].domain,
  failed_checks: failed,
  prospects,
};
console.log(JSON.stringify(result, null, 2));
process.exit(failed.length === 0 ? 0 : 1);
