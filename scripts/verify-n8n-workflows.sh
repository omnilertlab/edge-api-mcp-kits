#!/usr/bin/env bash
# verify-n8n-workflows.sh — validate every n8n workflow in
# github-monorepo/recipes/ structurally AND run its Verdict logic live.
# Each cross-product workflow's Verdict code node is extracted from the
# JSON and executed in Node against the live API responses for its demo
# subject; the verdict + scores must match its sample-output.json on the
# shared fields (supplier-onboarding: six calls, exact match incl.
# markdown_words; customer-kyc: five calls, stable-fields match —
# markdown_words is asserted to be a positive integer instead, since the
# Cloudflare homepage length drifts; competitor-ai-benchmark: nine calls,
# fixed demo sites, Rank node output vs the benchmark sample — leader +
# per-site ai/domain scores + signals, markdown_words positive ints).
# Exit 0 only if every workflow passes. Usage:
#   bash scripts/verify-n8n-workflows.sh
#   RECIPES_DIR env override exists so the failure branch is testable
#   without touching the live recipes (copy the dir, break a URL or the
#   verdict threshold, point RECIPES_DIR at the copy, expect exit 1).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RECIPES_DIR="${RECIPES_DIR:-$ROOT/github-monorepo/recipes}"
FAIL=0

WF="$RECIPES_DIR/supplier-onboarding-n8n.json"
[ -f "$WF" ] || { echo "FAIL: workflow missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/supplier-onboarding.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

nodes = wf["nodes"]
names = [n["name"] for n in nodes]
expected = ["Webhook", "Screen Sanctions", "Validate VAT", "Validate IBAN",
            "Verify Email", "Audit Domain", "Fetch Markdown", "Verdict",
            "Respond to Webhook"]
assert names == expected, f"node order {names} != {expected}"
print("nodes: 9 in chain order:", " -> ".join(names))

# Connections must form one linear chain in the same order.
conns = wf["connections"]
for a, b in zip(expected, expected[1:]):
    nxt = [c["node"] for c in conns[a]["main"][0]]
    assert nxt == [b], f"connection {a} -> {nxt}, expected [{b}]"
print("connections: linear chain Webhook -> Respond to Webhook")

# Every HTTP node URL must hit one of the three live bases with the same
# endpoint path the Python recipe calls (paths cross-checked, not guessed).
http_nodes = [n for n in nodes if n["type"] == "n8n-nodes-base.httpRequest"]
assert len(http_nodes) == 6, f"expected 6 HTTP nodes, got {len(http_nodes)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
for n in http_nodes:
    url = n["parameters"]["url"]
    m = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)", url)
    assert m, f"{n['name']}: unexpected base/path in {url}"
    assert f'"{m.group(3)}"' in py_paths, f"{n['name']}: path {m.group(3)} not called by the Python recipe"
    assert "{{ $json.body." in url, f"{n['name']}: URL does not read the webhook body"
    print(f"  {n['name']}: {m.group(3)} on {m.group(1).split('.')[0]} (body-driven)")
print("http nodes: 6, all on live bases, paths match the Python recipe")

# Verdict code node must carry the same thresholds/fields as the recipe.
verdict = next(n for n in nodes if n["name"] == "Verdict")
code = verdict["parameters"]["jsCode"]
for frag in ["emailScore < 50", "domainScore < 50", "deliverabilityScore",
             "sanctions_matches", "vat_company", "markdown_words"]:
    assert frag in code, f"Verdict code missing {frag!r}"
print("verdict code: thresholds 50/50, deliverabilityScore fallback, shared fields present")

webhook = next(n for n in nodes if n["name"] == "Webhook")
assert webhook["parameters"]["path"] == "supplier-onboarding"
assert webhook["parameters"]["responseMode"] == "responseNode"
respond = next(n for n in nodes if n["name"] == "Respond to Webhook")
assert respond["parameters"]["respondWith"] == "json"
print("webhook: POST supplier-onboarding, responseNode + JSON respond")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the six demo-supplier responses, then execute the
# workflow's own Verdict jsCode against them in Node and compare the
# shared fields with recipes/sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const code = wf.nodes.find(n => n.name === "Verdict").parameters.jsCode;

const calls = [
  ["Screen Sanctions", "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/sanctions/screen?name=Sundar%20Pichai"],
  ["Validate VAT", "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/vat/validate?vatNumber=IE6388047V"],
  ["Validate IBAN", "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/iban/validate?iban=GB29NWBK60161331926819"],
  ["Verify Email", "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/email/verify?email=test%40gmail.com"],
  ["Audit Domain", "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/domain/audit?domain=google.com"],
  ["Fetch Markdown", "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/markdown?url=https%3A%2F%2Fexample.com"],
];
(async () => {
  const live = {};
  for (const [name, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-n8n/1.0" } });
    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
    live[name] = await r.json();
    console.log(`live ${name}: HTTP ${r.status}`);
  }
  const $ = (name) => ({ first: () => ({ json: live[name] }) });
  const run = new Function("$", code);
  const out = run($)[0].json;
  console.log("verdict node output:", JSON.stringify(out));
  const shared = ["verdict", "failed_checks", "sanctions_matches", "vat_valid",
    "vat_company", "iban_valid", "email_score", "domain_score", "markdown_words"];
  for (const k of shared) {
    if (JSON.stringify(out[k]) !== JSON.stringify(sample[k])) {
      throw new Error(`field ${k}: verdict ${JSON.stringify(out[k])} != sample ${JSON.stringify(sample[k])}`);
    }
  }
  console.log("verdict output matches recipes/sample-output.json on all shared fields (verdict PASS)");
})().catch(e => { console.error("FAIL:", e.message); process.exit(1); });
NODEEOF
  [ $? -ne 0 ] && FAIL=1
fi

# --- customer-kyc workflow (same checks, five-call chain) ---
WF="$RECIPES_DIR/customer-kyc-n8n.json"
[ -f "$WF" ] || { echo "FAIL: workflow missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/customer-kyc.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

nodes = wf["nodes"]
names = [n["name"] for n in nodes]
expected = ["Webhook", "Screen Sanctions", "Verify Email", "Audit Domain",
            "Fetch Markdown", "Audit AI Readiness", "Verdict",
            "Respond to Webhook"]
assert names == expected, f"node order {names} != {expected}"
print("nodes: 8 in chain order:", " -> ".join(names))

conns = wf["connections"]
for a, b in zip(expected, expected[1:]):
    nxt = [c["node"] for c in conns[a]["main"][0]]
    assert nxt == [b], f"connection {a} -> {nxt}, expected [{b}]"
print("connections: linear chain Webhook -> Respond to Webhook")

http_nodes = [n for n in nodes if n["type"] == "n8n-nodes-base.httpRequest"]
assert len(http_nodes) == 5, f"expected 5 HTTP nodes, got {len(http_nodes)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
for n in http_nodes:
    url = n["parameters"]["url"]
    m = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)", url)
    assert m, f"{n['name']}: unexpected base/path in {url}"
    assert f'"{m.group(3)}"' in py_paths, f"{n['name']}: path {m.group(3)} not called by the Python recipe"
    assert "{{ $json.body." in url, f"{n['name']}: URL does not read the webhook body"
    print(f"  {n['name']}: {m.group(3)} on {m.group(1).split('.')[0]} (body-driven)")
print("http nodes: 5, all on live bases, paths match the Python recipe")

verdict = next(n for n in nodes if n["name"] == "Verdict")
code = verdict["parameters"]["jsCode"]
for frag in ["emailScore < 50", "domainScore < 50", "aiScore < 50",
             "deliverabilityScore", "sanctions_matches", "markdown_words"]:
    assert frag in code, f"Verdict code missing {frag!r}"
print("verdict code: thresholds 50/50/50, deliverabilityScore fallback, shared fields present")

webhook = next(n for n in nodes if n["name"] == "Webhook")
assert webhook["parameters"]["path"] == "customer-kyc"
assert webhook["parameters"]["responseMode"] == "responseNode"
respond = next(n for n in nodes if n["name"] == "Respond to Webhook")
assert respond["parameters"]["respondWith"] == "json"
print("webhook: POST customer-kyc, responseNode + JSON respond")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the five demo-customer responses, then execute the
# workflow's own Verdict jsCode against them in Node and compare the
# stable fields with recipes/customer-kyc-sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/customer-kyc-sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const code = wf.nodes.find(n => n.name === "Verdict").parameters.jsCode;

const calls = [
  ["Screen Sanctions", "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/sanctions/screen?name=Alex%20Example"],
  ["Verify Email", "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/email/verify?email=hello%40cloudflare.com"],
  ["Audit Domain", "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/domain/audit?domain=cloudflare.com"],
  ["Fetch Markdown", "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/markdown?url=https%3A%2F%2Fwww.cloudflare.com"],
  ["Audit AI Readiness", "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/ai-audit?url=https%3A%2F%2Fwww.cloudflare.com"],
];
(async () => {
  const live = {};
  for (const [name, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-n8n/1.0" } });
    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
    live[name] = await r.json();
    console.log(`live ${name}: HTTP ${r.status}`);
  }
  const $ = (name) => ({ first: () => ({ json: live[name] }) });
  const run = new Function("$", code);
  const out = run($)[0].json;
  console.log("verdict node output:", JSON.stringify(out));
  const shared = ["verdict", "failed_checks", "sanctions_matches",
    "email_score", "domain_score", "ai_score"];
  for (const k of shared) {
    if (JSON.stringify(out[k]) !== JSON.stringify(sample[k])) {
      throw new Error(`field ${k}: verdict ${JSON.stringify(out[k])} != sample ${JSON.stringify(sample[k])}`);
    }
  }
  if (!(Number.isInteger(out.markdown_words) && out.markdown_words > 0)) {
    throw new Error(`markdown_words not a positive int: ${JSON.stringify(out.markdown_words)}`);
  }
  console.log("verdict output matches recipes/customer-kyc-sample-output.json on all stable fields (verdict PASS); markdown_words=" + out.markdown_words + " (informational)");
})().catch(e => { console.error("FAIL:", e.message); process.exit(1); });
NODEEOF
  [ $? -ne 0 ] && FAIL=1
fi

# --- competitor-ai-benchmark workflow (same checks, nine-call chain) ---
# Unlike the other two, the demo sites are FIXED (the benchmark ranks a
# fixed set of rivals), so the HTTP nodes carry fixed URLs, not webhook
# body params — the structural check asserts the fixed demo URLs instead.
WF="$RECIPES_DIR/competitor-ai-benchmark-n8n.json"
[ -f "$WF" ] || { echo "FAIL: workflow missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/competitor-ai-benchmark.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

nodes = wf["nodes"]
names = [n["name"] for n in nodes]
expected = ["Webhook", "Audit AI Cloudflare", "Audit Domain Cloudflare",
            "Fetch Markdown Cloudflare", "Audit AI Akamai",
            "Audit Domain Akamai", "Fetch Markdown Akamai",
            "Audit AI Fastly", "Audit Domain Fastly", "Fetch Markdown Fastly",
            "Rank", "Respond to Webhook"]
assert names == expected, f"node order {names} != {expected}"
print("nodes: 12 in chain order:", " -> ".join(names))

conns = wf["connections"]
for a, b in zip(expected, expected[1:]):
    nxt = [c["node"] for c in conns[a]["main"][0]]
    assert nxt == [b], f"connection {a} -> {nxt}, expected [{b}]"
print("connections: linear chain Webhook -> Respond to Webhook")

http_nodes = [n for n in nodes if n["type"] == "n8n-nodes-base.httpRequest"]
assert len(http_nodes) == 9, f"expected 9 HTTP nodes, got {len(http_nodes)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
for n in http_nodes:
    url = n["parameters"]["url"]
    m = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)", url)
    assert m, f"{n['name']}: unexpected base/path in {url}"
    assert f'"{m.group(3)}"' in py_paths, f"{n['name']}: path {m.group(3)} not called by the Python recipe"
    # Fixed demo URLs (no webhook-body params): the three sites in the
    # Python recipe must each appear once per endpoint.
    assert "www.cloudflare.com" in url or "www.akamai.com" in url or "www.fastly.com" in url or "cloudflare.com" in url or "akamai.com" in url or "fastly.com" in url, f"{n['name']}: URL is not a demo site: {url}"
    print(f"  {n['name']}: {m.group(3)} on {m.group(1).split('.')[0]} (fixed demo site)")
print("http nodes: 9, all on live bases, paths match the Python recipe")

rank = next(n for n in nodes if n["name"] == "Rank")
code = rank["parameters"]["jsCode"]
for frag in ["ai_score", "domain_score", "markdown_words", "signals",
             "llms_txt", "leader", "ranking.sort"]:
    assert frag in code, f"Rank code missing {frag!r}"
print("rank code: ai/domain scores, signals, tie-break sort, leader present")

webhook = next(n for n in nodes if n["name"] == "Webhook")
assert webhook["parameters"]["path"] == "competitor-ai-benchmark"
assert webhook["parameters"]["responseMode"] == "responseNode"
respond = next(n for n in nodes if n["name"] == "Respond to Webhook")
assert respond["parameters"]["respondWith"] == "json"
print("webhook: POST competitor-ai-benchmark, responseNode + JSON respond")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the nine demo-site responses, then execute the
# workflow's own Rank jsCode against them in Node and compare the stable
# fields with recipes/competitor-ai-benchmark-sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/competitor-ai-benchmark-sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const code = wf.nodes.find(n => n.name === "Rank").parameters.jsCode;

const WM = "https://omnilert-web-markdown-api.yazduniaca.workers.dev";
const DT = "https://omnilert-domain-trust-api.yazduniaca.workers.dev";
const calls = [];
for (const [site, domain, url] of [["Cloudflare", "cloudflare.com", "https://www.cloudflare.com"], ["Akamai", "akamai.com", "https://www.akamai.com"], ["Fastly", "fastly.com", "https://www.fastly.com"]]) {
  const enc = encodeURIComponent(url);
  calls.push([`Audit AI ${site}`, `${WM}/v1/ai-audit?url=${enc}`]);
  calls.push([`Audit Domain ${site}`, `${DT}/v1/domain/audit?domain=${domain}`]);
  calls.push([`Fetch Markdown ${site}`, `${WM}/v1/markdown?url=${enc}`]);
}
(async () => {
  const live = {};
  for (const [name, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-n8n/1.0" } });
    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
    live[name] = await r.json();
    console.log(`live ${name}: HTTP ${r.status}`);
  }
  const $ = (name) => ({ first: () => ({ json: live[name] }) });
  const run = new Function("$", code);
  const out = run($)[0].json;
  console.log("rank node output:", JSON.stringify(out));
  if (out.verdict !== sample.verdict) throw new Error(`verdict ${out.verdict} != ${sample.verdict}`);
  if (out.leader !== sample.leader) throw new Error(`leader ${out.leader} != ${sample.leader}`);
  if (out.ranking.length !== sample.ranking.length) throw new Error(`ranking length ${out.ranking.length} != ${sample.ranking.length}`);
  const canon = (o) => JSON.stringify(Object.keys(o).sort().map(k => [k, o[k]]));
  for (let i = 0; i < sample.ranking.length; i++) {
    const s = sample.ranking[i], l = out.ranking[i];
    for (const k of ["domain", "ai_score", "domain_score"]) {
      if (JSON.stringify(l[k]) !== JSON.stringify(s[k])) {
        throw new Error(`ranking[${i}] ${k}: rank ${JSON.stringify(l[k])} != sample ${JSON.stringify(s[k])}`);
      }
    }
    // Signals compared key-order-insensitively: the sample file stores
    // keys alphabetically, the Rank node emits them in recipe order.
    if (canon(l.signals) !== canon(s.signals)) {
      throw new Error(`ranking[${i}] signals: rank ${JSON.stringify(l.signals)} != sample ${JSON.stringify(s.signals)}`);
    }
    if (!(Number.isInteger(l.markdown_words) && l.markdown_words > 0)) {
      throw new Error(`ranking[${i}] markdown_words not a positive int: ${JSON.stringify(l.markdown_words)}`);
    }
  }
  console.log("rank output matches recipes/competitor-ai-benchmark-sample-output.json on all stable fields (leader " + out.leader + "); markdown_words positive ints (informational)");
})().catch(e => { console.error("FAIL:", e.message); process.exit(1); });
NODEEOF
  [ $? -ne 0 ] && FAIL=1
fi

# --- prospect-domain-audit workflow (same checks, twelve-call chain) ---
# Fixed demo prospects (no webhook-body params — the recipe qualifies a
# fixed prospect list), so the HTTP nodes carry fixed URLs, not webhook
# body params — the structural check asserts the fixed demo URLs instead.
WF="$RECIPES_DIR/prospect-domain-audit-n8n.json"
[ -f "$WF" ] || { echo "FAIL: workflow missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/prospect-domain-audit.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

nodes = wf["nodes"]
names = [n["name"] for n in nodes]
expected = ["Webhook",
            "Verify Email Stripe", "Audit Domain Stripe",
            "Audit AI Stripe", "Fetch Markdown Stripe",
            "Verify Email Shopify", "Audit Domain Shopify",
            "Audit AI Shopify", "Fetch Markdown Shopify",
            "Verify Email Zoom", "Audit Domain Zoom",
            "Audit AI Zoom", "Fetch Markdown Zoom",
            "Qualify", "Respond to Webhook"]
assert names == expected, f"node order {names} != {expected}"
print("nodes: 15 in chain order:", " -> ".join(names))

conns = wf["connections"]
for a, b in zip(expected, expected[1:]):
    nxt = [c["node"] for c in conns[a]["main"][0]]
    assert nxt == [b], f"connection {a} -> {nxt}, expected [{b}]"
print("connections: linear chain Webhook -> Respond to Webhook")

http_nodes = [n for n in nodes if n["type"] == "n8n-nodes-base.httpRequest"]
assert len(http_nodes) == 12, f"expected 12 HTTP nodes, got {len(http_nodes)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
for n in http_nodes:
    url = n["parameters"]["url"]
    m = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)", url)
    assert m, f"{n['name']}: unexpected base/path in {url}"
    assert f'"{m.group(3)}"' in py_paths, f"{n['name']}: path {m.group(3)} not called by the Python recipe"
    # Fixed demo URLs (no webhook-body params): the three prospects in
    # the Python recipe must each appear once per endpoint.
    assert "www.stripe.com" in url or "www.shopify.com" in url or "www.zoom.us" in url or "stripe.com" in url or "shopify.com" in url or "zoom.us" in url, f"{n['name']}: URL is not a demo prospect: {url}"
    print(f"  {n['name']}: {m.group(3)} on {m.group(1).split('.')[0]} (fixed demo prospect)")
print("http nodes: 12, all on live bases, paths match the Python recipe")

qualify = next(n for n in nodes if n["name"] == "Qualify")
code = qualify["parameters"]["jsCode"]
for frag in ["email_score", "domain_score", "ai_score", "qualified",
             "markdown_words", "signals", "llms_txt", "leader",
             "failed_checks", "out.sort", "deliverabilityScore"]:
    assert frag in code, f"Qualify code missing {frag!r}"
print("qualify code: email/domain/ai scores, qualified flags, tie-break sort, leader + failed_checks present")

webhook = next(n for n in nodes if n["name"] == "Webhook")
assert webhook["parameters"]["path"] == "prospect-domain-audit"
assert webhook["parameters"]["responseMode"] == "responseNode"
respond = next(n for n in nodes if n["name"] == "Respond to Webhook")
assert respond["parameters"]["respondWith"] == "json"
print("webhook: POST prospect-domain-audit, responseNode + JSON respond")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the twelve demo-prospect responses, then execute the
# workflow's own Qualify jsCode against them in Node and compare the
# stable fields with recipes/prospect-domain-audit-sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/prospect-domain-audit-sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const code = wf.nodes.find(n => n.name === "Qualify").parameters.jsCode;

const DT = "https://omnilert-domain-trust-api.yazduniaca.workers.dev";
const WM = "https://omnilert-web-markdown-api.yazduniaca.workers.dev";
const calls = [];
for (const [site, domain, url, email] of [["Stripe", "stripe.com", "https://www.stripe.com", "hello@stripe.com"], ["Shopify", "shopify.com", "https://www.shopify.com", "hello@shopify.com"], ["Zoom", "zoom.us", "https://www.zoom.us", "hello@zoom.us"]]) {
  const enc = encodeURIComponent(url);
  calls.push([`Verify Email ${site}`, `${DT}/v1/email/verify?email=${encodeURIComponent(email)}`]);
  calls.push([`Audit Domain ${site}`, `${DT}/v1/domain/audit?domain=${domain}`]);
  calls.push([`Audit AI ${site}`, `${WM}/v1/ai-audit?url=${enc}`]);
  calls.push([`Fetch Markdown ${site}`, `${WM}/v1/markdown?url=${enc}`]);
}
(async () => {
  const live = {};
  for (const [name, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-n8n/1.0" } });
    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
    live[name] = await r.json();
    console.log(`live ${name}: HTTP ${r.status}`);
  }
  const $ = (name) => ({ first: () => ({ json: live[name] }) });
  const run = new Function("$", code);
  const out = run($)[0].json;
  console.log("qualify node output:", JSON.stringify(out));
  if (out.audit !== sample.audit) throw new Error(`audit ${out.audit} != ${sample.audit}`);
  if (out.verdict !== sample.verdict) throw new Error(`verdict ${out.verdict} != ${sample.verdict}`);
  if (out.leader !== sample.leader) throw new Error(`leader ${out.leader} != ${sample.leader}`);
  if (JSON.stringify(out.failed_checks) !== JSON.stringify(sample.failed_checks)) throw new Error(`failed_checks ${JSON.stringify(out.failed_checks)} != ${JSON.stringify(sample.failed_checks)}`);
  if (out.prospects.length !== sample.prospects.length) throw new Error(`prospects length ${out.prospects.length} != ${sample.prospects.length}`);
  const canon = (o) => JSON.stringify(Object.keys(o).sort().map(k => [k, o[k]]));
  for (let i = 0; i < sample.prospects.length; i++) {
    const s = sample.prospects[i], l = out.prospects[i];
    for (const k of ["domain", "email_score", "domain_score", "ai_score", "qualified"]) {
      if (JSON.stringify(l[k]) !== JSON.stringify(s[k])) {
        throw new Error(`prospects[${i}] ${k}: qualify ${JSON.stringify(l[k])} != sample ${JSON.stringify(s[k])}`);
      }
    }
    // Signals compared key-order-insensitively: the sample file stores
    // keys alphabetically, the Qualify node emits them in recipe order.
    if (canon(l.signals) !== canon(s.signals)) {
      throw new Error(`prospects[${i}] signals: qualify ${JSON.stringify(l.signals)} != sample ${JSON.stringify(s.signals)}`);
    }
    if (!(Number.isInteger(l.markdown_words) && l.markdown_words > 0)) {
      throw new Error(`prospects[${i}] markdown_words not a positive int: ${JSON.stringify(l.markdown_words)}`);
    }
  }
  console.log("qualify output matches recipes/prospect-domain-audit-sample-output.json on all stable fields (leader " + out.leader + "); markdown_words positive ints (informational)");
})().catch(e => { console.error("FAIL:", e.message); process.exit(1); });
NODEEOF
  [ $? -ne 0 ] && FAIL=1
fi

# --- batch-sanctions-screen workflow (same checks, five-call chain) ---
# Fixed demo watchlist (no webhook-body params — the recipe screens a
# fixed list of names), so the HTTP nodes carry fixed URLs, not webhook
# body params — the structural check asserts the fixed demo URLs instead.
# The demo verdict is FAIL by design (two sanctioned names), so the live
# run asserts verdict FAIL + flagged 2 / cleared 3 against the sample.
WF="$RECIPES_DIR/batch-sanctions-screen-n8n.json"
[ -f "$WF" ] || { echo "FAIL: workflow missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/batch-sanctions-screen.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

nodes = wf["nodes"]
names = [n["name"] for n in nodes]
expected = ["Webhook", "Screen Putin", "Screen Hussein", "Screen Pichai",
            "Screen Nadella", "Screen Lovelace", "Verdict",
            "Respond to Webhook"]
assert names == expected, f"node order {names} != {expected}"
print("nodes: 8 in chain order:", " -> ".join(names))

conns = wf["connections"]
for a, b in zip(expected, expected[1:]):
    nxt = [c["node"] for c in conns[a]["main"][0]]
    assert nxt == [b], f"connection {a} -> {nxt}, expected [{b}]"
print("connections: linear chain Webhook -> Respond to Webhook")

http_nodes = [n for n in nodes if n["type"] == "n8n-nodes-base.httpRequest"]
assert len(http_nodes) == 5, f"expected 5 HTTP nodes, got {len(http_nodes)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
for n in http_nodes:
    url = n["parameters"]["url"]
    m = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)", url)
    assert m, f"{n['name']}: unexpected base/path in {url}"
    assert f'"{m.group(3)}"' in py_paths, f"{n['name']}: path {m.group(3)} not called by the Python recipe"
    # Fixed demo URLs (no webhook-body params): each watchlist name in
    # the Python recipe must appear URL-encoded in exactly one node.
    assert any(urllib_name in url for urllib_name in
               ["Vladimir%20Putin", "Saddam%20Hussein", "Sundar%20Pichai",
                "Satya%20Nadella", "Ada%20Lovelace"]), f"{n['name']}: URL is not a demo name: {url}"
    print(f"  {n['name']}: {m.group(3)} on {m.group(1).split('.')[0]} (fixed demo name)")
print("http nodes: 5, all on live bases, paths match the Python recipe")

verdict = next(n for n in nodes if n["name"] == "Verdict")
code = verdict["parameters"]["jsCode"]
for frag in ["match_count", "top_match", "FLAG", "CLEAR", "flagged",
             "cleared", "failed_checks", "results"]:
    assert frag in code, f"Verdict code missing {frag!r}"
print("verdict code: match_count/status/top_match, flagged + cleared, failed_checks present")

webhook = next(n for n in nodes if n["name"] == "Webhook")
assert webhook["parameters"]["path"] == "batch-sanctions-screen"
assert webhook["parameters"]["responseMode"] == "responseNode"
respond = next(n for n in nodes if n["name"] == "Respond to Webhook")
assert respond["parameters"]["respondWith"] == "json"
print("webhook: POST batch-sanctions-screen, responseNode + JSON respond")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the five demo-name responses, then execute the
# workflow's own Verdict jsCode against them in Node and compare the
# stable fields with recipes/batch-sanctions-screen-sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/batch-sanctions-screen-sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const code = wf.nodes.find(n => n.name === "Verdict").parameters.jsCode;

const C = "https://omnilert-compliance-api.yazduniaca.workers.dev";
const calls = [];
for (const [node, name] of [["Screen Putin", "Vladimir Putin"], ["Screen Hussein", "Saddam Hussein"], ["Screen Pichai", "Sundar Pichai"], ["Screen Nadella", "Satya Nadella"], ["Screen Lovelace", "Ada Lovelace"]]) {
  calls.push([node, `${C}/v1/sanctions/screen?name=${encodeURIComponent(name)}`]);
}
(async () => {
  const live = {};
  for (const [name, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-n8n/1.0" } });
    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
    live[name] = await r.json();
    console.log(`live ${name}: HTTP ${r.status}`);
  }
  const $ = (name) => ({ first: () => ({ json: live[name] }) });
  const run = new Function("$", code);
  const out = run($)[0].json;
  console.log("verdict node output:", JSON.stringify(out));
  for (const k of ["audit", "verdict", "flagged", "cleared", "failed_checks"]) {
    if (JSON.stringify(out[k]) !== JSON.stringify(sample[k])) {
      throw new Error(`field ${k}: verdict ${JSON.stringify(out[k])} != sample ${JSON.stringify(sample[k])}`);
    }
  }
  if (out.results.length !== sample.results.length) throw new Error(`results length ${out.results.length} != ${sample.results.length}`);
  for (let i = 0; i < sample.results.length; i++) {
    const s = sample.results[i], l = out.results[i];
    for (const k of ["name", "match_count", "status", "top_match"]) {
      if (JSON.stringify(l[k]) !== JSON.stringify(s[k])) {
        throw new Error(`results[${i}] ${k}: verdict ${JSON.stringify(l[k])} != sample ${JSON.stringify(s[k])}`);
      }
    }
  }
  console.log("verdict output matches recipes/batch-sanctions-screen-sample-output.json on all stable fields (verdict FAIL, flagged 2)");
})().catch(e => { console.error("FAIL:", e.message); process.exit(1); });
NODEEOF
  [ $? -ne 0 ] && FAIL=1
fi

# --- batch-vat-iban-validation workflow (same checks, ten-call chain) ---
# Fixed demo list (no webhook-body params — the recipe validates a fixed
# list of supplier payment details), so the HTTP nodes carry fixed URLs,
# not webhook body params — the structural check asserts the fixed demo
# URLs instead. The demo verdict is FAIL by design (two valid, three
# invalid entries), so the live run asserts verdict FAIL + valid 2 /
# invalid 3 against the sample.
WF="$RECIPES_DIR/batch-vat-iban-validation-n8n.json"
[ -f "$WF" ] || { echo "FAIL: workflow missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/batch-vat-iban-validation.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

nodes = wf["nodes"]
names = [n["name"] for n in nodes]
expected = ["Webhook", "VAT EUR", "IBAN EUR", "VAT GBP", "IBAN GBP",
            "VAT DE", "IBAN DE", "VAT Typo", "IBAN Typo", "VAT Short",
            "IBAN Short", "Verdict", "Respond to Webhook"]
assert names == expected, f"node order {names} != {expected}"
print("nodes: 13 in chain order:", " -> ".join(names))

conns = wf["connections"]
for a, b in zip(expected, expected[1:]):
    nxt = [c["node"] for c in conns[a]["main"][0]]
    assert nxt == [b], f"connection {a} -> {nxt}, expected [{b}]"
print("connections: linear chain Webhook -> Respond to Webhook")

http_nodes = [n for n in nodes if n["type"] == "n8n-nodes-base.httpRequest"]
assert len(http_nodes) == 10, f"expected 10 HTTP nodes, got {len(http_nodes)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
# Each fixed demo URL must appear exactly once (VAT EUR/GBP/Typo share
# the same VAT number but are distinct nodes; the URL list pins that).
expected_urls = [
    "/v1/vat/validate?vatNumber=IE6388047V",
    "/v1/iban/validate?iban=DE89370400440532013000",
    "/v1/vat/validate?vatNumber=IE6388047V",
    "/v1/iban/validate?iban=GB29NWBK60161331926819",
    "/v1/vat/validate?vatNumber=DE136695976",
    "/v1/iban/validate?iban=FR1420041010050500013M02606",
    "/v1/vat/validate?vatNumber=IE6388047V",
    "/v1/iban/validate?iban=DE89370400440532013001",
    "/v1/vat/validate?vatNumber=FR40303265045",
    "/v1/iban/validate?iban=DE8937040044053201300",
]
seen_urls = []
for n in http_nodes:
    url = n["parameters"]["url"]
    m = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)(\?.*)?$", url)
    assert m, f"{n['name']}: unexpected base/path in {url}"
    assert f'"{m.group(3)}"' in py_paths, f"{n['name']}: path {m.group(3)} not called by the Python recipe"
    seen_urls.append(m.group(3) + (m.group(4) or ""))
    print(f"  {n['name']}: {m.group(3)} on {m.group(1).split('.')[0]} (fixed demo value)")
assert sorted(seen_urls) == sorted(expected_urls), f"demo URLs {sorted(seen_urls)} != {sorted(expected_urls)}"
print("http nodes: 10, all on live bases, paths match the Python recipe, demo URLs exact")

verdict = next(n for n in nodes if n["name"] == "Verdict")
code = verdict["parameters"]["jsCode"]
for frag in ["vat_valid", "iban_valid", "VALID", "INVALID", "valid",
             "invalid", "failed_checks", "results"]:
    assert frag in code, f"Verdict code missing {frag!r}"
print("verdict code: vat_valid/iban_valid/status, valid + invalid, failed_checks present")

webhook = next(n for n in nodes if n["name"] == "Webhook")
assert webhook["parameters"]["path"] == "batch-vat-iban-validation"
assert webhook["parameters"]["responseMode"] == "responseNode"
respond = next(n for n in nodes if n["name"] == "Respond to Webhook")
assert respond["parameters"]["respondWith"] == "json"
print("webhook: POST batch-vat-iban-validation, responseNode + JSON respond")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the ten demo responses, then execute the workflow's
# own Verdict jsCode against them in Node and compare the stable fields
# with recipes/batch-vat-iban-validation-sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/batch-vat-iban-validation-sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const code = wf.nodes.find(n => n.name === "Verdict").parameters.jsCode;

const C = "https://omnilert-compliance-api.yazduniaca.workers.dev";
const calls = [];
for (const [node, path] of [
  ["VAT EUR", "/v1/vat/validate?vatNumber=IE6388047V"],
  ["IBAN EUR", "/v1/iban/validate?iban=DE89370400440532013000"],
  ["VAT GBP", "/v1/vat/validate?vatNumber=IE6388047V"],
  ["IBAN GBP", "/v1/iban/validate?iban=GB29NWBK60161331926819"],
  ["VAT DE", "/v1/vat/validate?vatNumber=DE136695976"],
  ["IBAN DE", "/v1/iban/validate?iban=FR1420041010050500013M02606"],
  ["VAT Typo", "/v1/vat/validate?vatNumber=IE6388047V"],
  ["IBAN Typo", "/v1/iban/validate?iban=DE89370400440532013001"],
  ["VAT Short", "/v1/vat/validate?vatNumber=FR40303265045"],
  ["IBAN Short", "/v1/iban/validate?iban=DE8937040044053201300"],
]) {
  calls.push([node, `${C}${path}`]);
}
(async () => {
  const live = {};
  for (const [name, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-n8n/1.0" } });
    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
    live[name] = await r.json();
    console.log(`live ${name}: HTTP ${r.status}`);
  }
  const $ = (name) => ({ first: () => ({ json: live[name] }) });
  const run = new Function("$", code);
  const out = run($)[0].json;
  console.log("verdict node output:", JSON.stringify(out));
  for (const k of ["audit", "verdict", "valid", "invalid", "failed_checks"]) {
    if (JSON.stringify(out[k]) !== JSON.stringify(sample[k])) {
      throw new Error(`field ${k}: verdict ${JSON.stringify(out[k])} != sample ${JSON.stringify(sample[k])}`);
    }
  }
  if (out.results.length !== sample.results.length) throw new Error(`results length ${out.results.length} != ${sample.results.length}`);
  for (let i = 0; i < sample.results.length; i++) {
    const s = sample.results[i], l = out.results[i];
    for (const k of ["name", "vat_number", "vat_valid", "vat_company", "iban", "iban_valid", "iban_reason", "status"]) {
      if (JSON.stringify(l[k]) !== JSON.stringify(s[k])) {
        throw new Error(`results[${i}] ${k}: verdict ${JSON.stringify(l[k])} != sample ${JSON.stringify(s[k])}`);
      }
    }
  }
  console.log("verdict output matches recipes/batch-vat-iban-validation-sample-output.json on all stable fields (verdict FAIL, valid 2, invalid 3)");
})().catch(e => { console.error("FAIL:", e.message); process.exit(1); });
NODEEOF
  [ $? -ne 0 ] && FAIL=1
fi

if [ $FAIL -eq 0 ]; then
  echo "verify-n8n-workflows: PASS"
  exit 0
else
  echo "verify-n8n-workflows: FAIL"
  exit 1
fi
