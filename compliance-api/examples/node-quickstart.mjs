// OmniLertLab Compliance API quickstart (free tier: 25 req/day per IP).
// Set OMNILERT_API_KEY for a paid plan; without it the free tier is used.
// Node 18+ (global fetch, no dependencies).
const BASE = "https://omnilert-compliance-api.yazduniaca.workers.dev";

async function call(path, params = {}) {
  const url = `${BASE}${path}?${new URLSearchParams(params)}`;
  const headers = { Accept: "application/json" };
  if (process.env.OMNILERT_API_KEY) {
    headers.Authorization = `Bearer ${process.env.OMNILERT_API_KEY}`;
  }
  const res = await fetch(url, { headers });
  return res.json();
}

console.log(await call("/v1/sanctions/screen", { name: "Vladimir Putin" }));
console.log(await call("/v1/vat/validate", { vatNumber: "DE136695976" }));
console.log(await call("/v1/iban/validate", { iban: "GB29NWBK60161331926819" }));
