// OmniLertLab customer-kyc recipe: all three Edge APIs in one flow.
// Same five checks as customer-kyc.py (sanctions, email, domain,
// webpage-to-Markdown, AI-readiness audit). Verdict is PASS only when:
// no sanctions match, email score >= 50, domain score >= 50 and
// AI-readiness score >= 50. Markdown word count is reported, not gated
// (homepage length moves with site updates).
// Set OMNILERT_API_KEY for a paid plan; without it the free tier is used.
// Node 18+ (global fetch, no dependencies).
// Base URLs can be overridden for testing via COMPLIANCE_BASE /
// DOMAIN_TRUST_BASE / WEB_MARKDOWN_BASE.
const COMPLIANCE =
  process.env.COMPLIANCE_BASE ??
  "https://omnilert-compliance-api.yazduniaca.workers.dev";
const DOMAIN_TRUST =
  process.env.DOMAIN_TRUST_BASE ??
  "https://omnilert-domain-trust-api.yazduniaca.workers.dev";
const WEB_MARKDOWN =
  process.env.WEB_MARKDOWN_BASE ??
  "https://omnilert-web-markdown-api.yazduniaca.workers.dev";

// Demo customer: Cloudflare, Inc. (public company; contact name is a
// placeholder — "Alex Example" returns 0 sanctions matches).
const CUSTOMER = {
  company: "Cloudflare, Inc.",
  contactName: "Alex Example",
  email: "hello@cloudflare.com",
  domain: "cloudflare.com",
  website: "https://www.cloudflare.com",
};

async function call(base, path, params = {}) {
  const url = `${base}${path}?${new URLSearchParams(params)}`;
  const headers = { Accept: "application/json" };
  if (process.env.OMNILERT_API_KEY) {
    headers.Authorization = `Bearer ${process.env.OMNILERT_API_KEY}`;
  }
  const res = await fetch(url, { headers });
  return res.json();
}

const s = CUSTOMER;
const screen = await call(COMPLIANCE, "/v1/sanctions/screen", { name: s.contactName });
const email = await call(DOMAIN_TRUST, "/v1/email/verify", { email: s.email });
const domain = await call(DOMAIN_TRUST, "/v1/domain/audit", { domain: s.domain });
const page = await call(WEB_MARKDOWN, "/v1/markdown", { url: s.website });
const audit = await call(WEB_MARKDOWN, "/v1/ai-audit", { url: s.website });

const matches = screen.data?.matches ?? [];
const emailScore = email.data?.deliverabilityScore ?? email.data?.score ?? 0;
const domainScore = domain.data?.score ?? 0;
const aiScore = audit.data?.score ?? 0;

const failed = [];
if (matches.length) failed.push(`sanctions: ${matches.length} match(es) for ${s.contactName}`);
if (emailScore < 50) failed.push(`email: score ${emailScore} < 50`);
if (domainScore < 50) failed.push(`domain: score ${domainScore} < 50`);
if (aiScore < 50) failed.push(`ai-readiness: score ${aiScore} < 50`);

const result = {
  customer: s.company,
  verdict: failed.length ? "FAIL" : "PASS",
  failed_checks: failed,
  sanctions_matches: matches.length,
  email_score: emailScore,
  domain_score: domainScore,
  ai_score: aiScore,
  markdown_words: page.data?.wordCount,
};
console.log(JSON.stringify(result, null, 2));
process.exit(failed.length ? 1 : 0);
