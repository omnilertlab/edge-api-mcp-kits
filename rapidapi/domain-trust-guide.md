# Email and domain trust checks before you send

Listing: https://rapidapi.com/omnilertlab/api/omnilertlab-domain-trust?utm_source=github&utm_medium=distribution&utm_campaign=rapidapi-domain-trust-guide

- `GET /v1/email/verify?email=...` — syntax, role-account and
  disposable-domain detection, live MX and SPF, `deliverabilityScore`
  (0–100) and a human-readable `reason`.
- `GET /v1/domain/audit?domain=...` — SPF, DMARC, DKIM selectors, MX,
  CAA, DNS, RDAP, HTTPS reachability, a 0–100 `score` and `fixes`.

Subscribe on the listing, set `RAPIDAPI_KEY` to your RapidAPI key, and
call `https://omnilertlab-domain-trust.p.rapidapi.com` with headers `X-RapidAPI-Key: $RAPIDAPI_KEY`
and `X-RapidAPI-Host: omnilertlab-domain-trust.p.rapidapi.com`.
RapidAPI quotas (verify on listing): BASIC $0 — 25/day hard limit;
PRO $12/mo — 10,000/month; ULTRA $39/mo — 50,000/month;
MEGA $89/mo — 150,000/month. All hard limit (no per-request overage shown).

## TypeScript

```ts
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
```

## Python

```python
import os, requests

BASE, KEY = "https://omnilertlab-domain-trust.p.rapidapi.com", os.environ["RAPIDAPI_KEY"]

def get(path: str, **params) -> dict:
    r = requests.get(f"{BASE}{path}", params=params,
                     headers={"X-RapidAPI-Key": KEY, "X-RapidAPI-Host": "omnilertlab-domain-trust.p.rapidapi.com"}, timeout=30)
    if r.status_code == 429:
        raise RuntimeError("Tier exhausted — upgrade or wait")
    r.raise_for_status()
    return r.json()["data"]

check = get("/v1/email/verify", email="test@gmail.com")
sendable = (check["syntaxValid"] and not check["disposable"]
            and check["deliverabilityScore"] >= 70)
print({"sendable": sendable, "score": check["deliverabilityScore"],
       "reason": check["reason"]})

audit = get("/v1/domain/audit", domain="google.com")
print({"score": audit["score"], "fixes": audit["fixes"]})
```

## Where this fits

- Clean a list before a campaign: drop disposable/role addresses and
  low scores instead of paying for bounces and sender-reputation damage.
- Audit your own sending domain after any DNS change; work through
  `fixes` (missing DKIM/DMARC are the usual culprits) before the next send.
- Gate sign-up forms in real time, but cache results per domain —
  MX/SPF rarely change minute to minute.
