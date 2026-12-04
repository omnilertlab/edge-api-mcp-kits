#!/usr/bin/env bash
# verify-n8n-workflows.sh — validate every n8n workflow in
# github-monorepo/recipes/ structurally AND run its Verdict logic live.
# Each cross-product workflow's Verdict code node is extracted from the
# JSON and executed in Node against the live API responses for its demo
# subject; the verdict + scores must match its sample-output.json on the
# shared fields (supplier-onboarding: six calls, exact match incl.
# markdown_words; customer-kyc: five calls, stable-fields match —
# markdown_words is asserted to be a positive integer instead, since the
# Cloudflare homepage length drifts).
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

if [ $FAIL -eq 0 ]; then
  echo "verify-n8n-workflows: PASS"
  exit 0
else
  echo "verify-n8n-workflows: FAIL"
  exit 1
fi
