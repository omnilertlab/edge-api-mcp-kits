// OmniLertLab supplier-onboarding recipe: all three Edge APIs in one flow.
// Same six checks as supplier-onboarding.py (sanctions, VAT, IBAN, email,
// domain, webpage-to-Markdown). Verdict is PASS only when: no sanctions
// match, VAT valid, IBAN valid, email score >= 50 and domain score >= 50.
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

// Demo supplier: Google Ireland Limited (publicly listed VAT + domain).
const SUPPLIER = {
  company: "Google Ireland Limited",
  contactName: "Sundar Pichai",
  vatNumber: "IE6388047V",
  iban: "GB29NWBK60161331926819",
  email: "test@gmail.com",
  domain: "google.com",
  website: "https://example.com",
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

const s = SUPPLIER;
const screen = await call(COMPLIANCE, "/v1/sanctions/screen", { name: s.contactName });
const vat = await call(COMPLIANCE, "/v1/vat/validate", { vatNumber: s.vatNumber });
const iban = await call(COMPLIANCE, "/v1/iban/validate", { iban: s.iban });
const email = await call(DOMAIN_TRUST, "/v1/email/verify", { email: s.email });
const domain = await call(DOMAIN_TRUST, "/v1/domain/audit", { domain: s.domain });
const page = await call(WEB_MARKDOWN, "/v1/markdown", { url: s.website });

const matches = screen.data?.matches ?? [];
const vatValid = vat.data?.valid === true;
const ibanValid = iban.data?.valid === true;
const emailScore = email.data?.deliverabilityScore ?? email.data?.score ?? 0;
const domainScore = domain.data?.score ?? 0;

const failed = [];
if (matches.length) failed.push(`sanctions: ${matches.length} match(es) for ${s.contactName}`);
if (!vatValid) failed.push(`vat: ${s.vatNumber} not valid per VIES`);
if (!ibanValid) failed.push(`iban: ${s.iban} not valid`);
if (emailScore < 50) failed.push(`email: score ${emailScore} < 50`);
if (domainScore < 50) failed.push(`domain: score ${domainScore} < 50`);

const result = {
  supplier: s.company,
  verdict: failed.length ? "FAIL" : "PASS",
  failed_checks: failed,
  sanctions_matches: matches.length,
  vat_valid: vatValid,
  vat_company: vat.data?.name,
  iban_valid: ibanValid,
  email_score: emailScore,
  domain_score: domainScore,
  markdown_words: page.data?.wordCount,
};
console.log(JSON.stringify(result, null, 2));
process.exit(failed.length ? 1 : 0);
