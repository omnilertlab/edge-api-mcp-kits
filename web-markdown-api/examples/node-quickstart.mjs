// OmniLertLab Web Markdown API quickstart (free tier: 25 req/day per IP).
// Set OMNILERT_API_KEY for a paid plan; without it the free tier is used.
// Node 18+ (global fetch, no dependencies).
const BASE = "https://omnilert-web-markdown-api.yazduniaca.workers.dev";

async function call(path, params = {}) {
  const url = `${BASE}${path}?${new URLSearchParams(params)}`;
  const headers = { Accept: "application/json" };
  if (process.env.OMNILERT_API_KEY) {
    headers.Authorization = `Bearer ${process.env.OMNILERT_API_KEY}`;
  }
  const res = await fetch(url, { headers });
  return res.json();
}

console.log(await call("/v1/markdown", { url: "https://example.com" }));
console.log(await call("/v1/ai-audit", { url: "https://example.com" }));
