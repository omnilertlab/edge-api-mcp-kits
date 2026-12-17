// Domain Trust pre-send gate (OmniLertLab RapidAPI)
// Run: RAPIDAPI_KEY=<your key> npx tsx domain-trust-gate.ts
// Listing: https://rapidapi.com/omnilertlab/api/omnilertlab-domain-trust?utm_source=github&utm_medium=distribution&utm_campaign=rapidapi-domain-trust-guide
const BASE = "https://omnilertlab-domain-trust.p.rapidapi.com";
const KEY = process.env.RAPIDAPI_KEY!;

async function get<T>(path: string, params: Record<string, string>): Promise<T> {
  const qs = new URLSearchParams(params).toString();
  const res = await fetch(`${BASE}${path}?${qs}`, { headers: { "X-RapidAPI-Key": KEY, "X-RapidAPI-Host": "omnilertlab-domain-trust.p.rapidapi.com" } });
  if (res.status === 429) throw new Error("Tier exhausted — upgrade or wait");
  if (!res.ok) throw new Error(`HTTP ${res.status}: ${await res.text()}`);
  return (await res.json()).data as T;
}

interface EmailResult {
  email: string; syntaxValid: boolean; roleAccount: boolean;
  disposable: boolean; mxProvider: string | null;
  deliverabilityScore: number; reason: string;
}

const check = await get<EmailResult>("/v1/email/verify", { email: "test@gmail.com" });
// Pre-send gate: tune the threshold to your bounce tolerance.
const sendable = check.syntaxValid && !check.disposable && check.deliverabilityScore >= 70;
console.log({ sendable, score: check.deliverabilityScore, reason: check.reason });

const audit = await get<{ score: number; fixes: string[] }>(
  "/v1/domain/audit", { domain: "google.com" });
console.log({ score: audit.score, fixes: audit.fixes });
