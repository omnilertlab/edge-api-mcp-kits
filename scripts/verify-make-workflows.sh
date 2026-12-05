#!/usr/bin/env bash
# verify-make-workflows.sh — validate every Make scenario in
# github-monorepo/recipes/ structurally AND run its Verdict logic live.
# Each cross-product scenario's Verdict (Set multiple variables) formulas
# are evaluated by a small Make-formula interpreter in Node against the
# live API responses for its demo subject; the verdict + scores must
# match its sample-output.json on the shared fields (Make has no Code
# node, so the failed_checks list the n8n Verdict emits is not produced
# here — the scalar fields carry the same PASS/FAIL rules).
# Supplier-onboarding: six calls, exact match incl. markdown_words.
# Customer-kyc: five calls, stable-fields match — markdown_words is
# asserted to be a positive integer instead (homepage length drifts).
# Competitor-ai-benchmark: nine calls, fixed demo sites — leader +
# per-site ai/domain scores vs the benchmark sample, markdown_words
# positive ints; the leader formula's nested-ifs implement the
# (ai_score, domain_score) lexicographic max.
# Batch-sanctions-screen: five calls, fixed demo watchlist — per-name
# match_count (length of the matches array) + status FLAG/CLEAR vs the
# batch sample; the demo verdict is FAIL by design (two sanctioned
# names). Make has no arrays, so the top_match objects and the
# failed_checks list live only in the code recipes and n8n.
# Exit 0 only if every workflow passes. Usage:
#   bash scripts/verify-make-workflows.sh
#   RECIPES_DIR env override exists so the failure branch is testable
#   without touching the live recipes (copy the dir, break a URL or a
#   verdict threshold, point RECIPES_DIR at the copy, expect exit 1).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RECIPES_DIR="${RECIPES_DIR:-$ROOT/github-monorepo/recipes}"
FAIL=0

WF="$RECIPES_DIR/supplier-onboarding-make.json"
[ -f "$WF" ] || { echo "FAIL: scenario missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/supplier-onboarding.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

flow = wf["flow"]
modules = [m["module"] for m in flow]
expected = ["gateway:CustomWebHook"] + ["http:ActionSendData"] * 6 + ["util:SetVariables"]
assert modules == expected, f"module chain {modules} != {expected}"
ids = [m["id"] for m in flow]
assert ids == list(range(1, 9)), f"module ids {ids} != 1..8"
print("modules: 8 in chain order: webhook -> 6x HTTP -> SetVariables (Verdict)")

# Every HTTP module URL must hit one of the three live bases with the same
# endpoint path the Python recipe calls (paths cross-checked, not guessed).
http_mods = [m for m in flow if m["module"] == "http:ActionSendData"]
assert len(http_mods) == 6, f"expected 6 HTTP modules, got {len(http_mods)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
for m in http_mods:
    url = m["parameters"]["url"]
    assert m["parameters"]["method"] == "GET", f"module {m['id']}: not GET"
    assert m["parameters"].get("parseResponse") is True, f"module {m['id']}: parseResponse not true"
    mm = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)", url)
    assert mm, f"module {m['id']}: unexpected base/path in {url}"
    assert f'"{mm.group(3)}"' in py_paths, f"module {m['id']}: path {mm.group(3)} not called by the Python recipe"
    assert "{{1.body." in url, f"module {m['id']}: URL does not read the webhook body"
    print(f"  module {m['id']}: {mm.group(3)} on {mm.group(1).split('.')[0]} (body-driven)")

# Webhook trigger must be the supplier-onboarding hook.
hook = next(m for m in flow if m["module"] == "gateway:CustomWebHook")
assert hook["parameters"]["hook"] == "supplier-onboarding"
print("webhook: CustomWebHook supplier-onboarding")

# Verdict variables must carry the same thresholds/fields as the recipe.
verdict = next(m for m in flow if m["module"] == "util:SetVariables")
variables = {v["name"]: v["value"] for v in verdict["parameters"]["variables"]}
expected_vars = {
    "sanctions_matches": "{{length(2.data.matches)}}",
    "vat_valid": "{{3.data.valid}}",
    "vat_company": "{{3.data.name}}",
    "iban_valid": "{{4.data.valid}}",
    "email_score": "{{ifempty(5.data.deliverabilityScore; 5.data.score)}}",
    "domain_score": "{{6.data.score}}",
    "markdown_words": "{{7.data.wordCount}}",
}
assert set(variables) == set(expected_vars) | {"verdict"}, f"verdict variables {sorted(variables)}"
for k, v in expected_vars.items():
    assert variables[k] == v, f"variable {k}: {variables[k]!r} != {v!r}"
v = variables["verdict"]
for frag in ["length(2.data.matches) = 0", "3.data.valid", "4.data.valid",
             "ifempty(5.data.deliverabilityScore; 5.data.score) >= 50",
             "6.data.score >= 50", '"PASS"', '"FAIL"']:
    assert frag in v, f"verdict formula missing {frag!r}"
print("verdict variables: 8 scalars, thresholds 50/50, deliverabilityScore fallback, PASS/FAIL")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the six demo-supplier responses, then evaluate the
# scenario's own SetVariables formulas against them in Node and compare
# the shared fields with recipes/sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const vars = wf.flow.find(m => m.module === "util:SetVariables").parameters.variables;

// Minimal Make-formula evaluator: supports only the constructs this
// scenario uses — if(), and(), length(), ifempty(), module refs
// (N.data.path), comparisons (=, !=, >=, <=, >, <), numbers, booleans
// and double-quoted strings. Anything else throws, so a future formula
// edit that outgrows the evaluator fails loudly instead of silently.
function splitTop(s, sep) {
  const parts = []; let depth = 0, inStr = false, cur = "";
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (!inStr) {
      if (c === "(") depth++;
      if (c === ")") depth--;
      if (c === sep && depth === 0) { parts.push(cur); cur = ""; continue; }
    }
    cur += c;
  }
  parts.push(cur);
  return parts;
}
function findTopOp(s) {
  let depth = 0, inStr = false;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (inStr) continue;
    if (c === "(") depth++;
    if (c === ")") depth--;
    if (depth === 0) {
      for (const op of [">=", "<=", "!=", "=", ">", "<"]) {
        if (s.startsWith(op, i)) return [i, op];
      }
    }
  }
  return null;
}
function evalExpr(expr, ctx) {
  const s = expr.trim();
  const opAt = findTopOp(s);
  if (opAt) {
    const [i, op] = opAt;
    const a = evalExpr(s.slice(0, i), ctx);
    const b = evalExpr(s.slice(i + op.length), ctx);
    if (op === "=") return JSON.stringify(a) === JSON.stringify(b);
    if (op === "!=") return JSON.stringify(a) !== JSON.stringify(b);
    if (op === ">=") return a >= b;
    if (op === "<=") return a <= b;
    if (op === ">") return a > b;
    if (op === "<") return a < b;
  }
  const fn = s.match(/^([a-z]+)\((.*)\)$/s);
  if (fn) {
    const args = splitTop(fn[2], ";").map(a => evalExpr(a, ctx));
    switch (fn[1]) {
      case "if": if (args.length !== 3) throw new Error("if() needs 3 args"); return args[0] ? args[1] : args[2];
      case "and": return args.every(Boolean);
      case "length": if (!Array.isArray(args[0]) && typeof args[0] !== "string") throw new Error("length() on non-array"); return args[0].length;
      case "ifempty": if (args.length !== 2) throw new Error("ifempty() needs 2 args"); return (args[0] === null || args[0] === undefined || args[0] === "") ? args[1] : args[0];
      default: throw new Error(`unsupported function ${fn[1]}()`);
    }
  }
  if (/^".*"$/.test(s)) return JSON.parse(s);
  if (/^-?\d+(\.\d+)?$/.test(s)) return Number(s);
  if (s === "true") return true;
  if (s === "false") return false;
  const ref = s.match(/^(\d+)\.data((?:\.[A-Za-z0-9_]+)+)$/);
  if (ref) {
    let v = ctx[Number(ref[1])];
    if (!v || v.data === undefined) throw new Error(`no data for module ${ref[1]}`);
    for (const k of ref[2].slice(1).split(".")) v = v.data[k];
    return v;
  }
  throw new Error(`cannot evaluate formula fragment: ${s}`);
}

const calls = [
  [2, "Screen Sanctions", "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/sanctions/screen?name=Sundar%20Pichai"],
  [3, "Validate VAT", "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/vat/validate?vatNumber=IE6388047V"],
  [4, "Validate IBAN", "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/iban/validate?iban=GB29NWBK60161331926819"],
  [5, "Verify Email", "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/email/verify?email=test%40gmail.com"],
  [6, "Audit Domain", "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/domain/audit?domain=google.com"],
  [7, "Fetch Markdown", "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/markdown?url=https%3A%2F%2Fexample.com"],
];
(async () => {
  const live = {};
  for (const [id, name, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-make/1.0" } });
    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
    live[id] = await r.json();
    console.log(`live ${name}: HTTP ${r.status}`);
  }
  const out = {};
  for (const { name, value } of vars) {
    const m = value.match(/^\{\{(.*)\}\}$/s);
    if (!m) throw new Error(`variable ${name}: value is not a {{formula}}`);
    out[name] = evalExpr(m[1], live);
  }
  console.log("verdict variables output:", JSON.stringify(out));
  const shared = ["verdict", "sanctions_matches", "vat_valid", "vat_company",
    "iban_valid", "email_score", "domain_score", "markdown_words"];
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

# --- customer-kyc scenario (same checks, five-call chain) ---
WF="$RECIPES_DIR/customer-kyc-make.json"
[ -f "$WF" ] || { echo "FAIL: scenario missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/customer-kyc.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

flow = wf["flow"]
modules = [m["module"] for m in flow]
expected = ["gateway:CustomWebHook"] + ["http:ActionSendData"] * 5 + ["util:SetVariables"]
assert modules == expected, f"module chain {modules} != {expected}"
ids = [m["id"] for m in flow]
assert ids == list(range(1, 8)), f"module ids {ids} != 1..7"
print("modules: 7 in chain order: webhook -> 5x HTTP -> SetVariables (Verdict)")

http_mods = [m for m in flow if m["module"] == "http:ActionSendData"]
assert len(http_mods) == 5, f"expected 5 HTTP modules, got {len(http_mods)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
for m in http_mods:
    url = m["parameters"]["url"]
    assert m["parameters"]["method"] == "GET", f"module {m['id']}: not GET"
    assert m["parameters"].get("parseResponse") is True, f"module {m['id']}: parseResponse not true"
    mm = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)", url)
    assert mm, f"module {m['id']}: unexpected base/path in {url}"
    assert f'"{mm.group(3)}"' in py_paths, f"module {m['id']}: path {mm.group(3)} not called by the Python recipe"
    assert "{{1.body." in url, f"module {m['id']}: URL does not read the webhook body"
    print(f"  module {m['id']}: {mm.group(3)} on {mm.group(1).split('.')[0]} (body-driven)")

hook = next(m for m in flow if m["module"] == "gateway:CustomWebHook")
assert hook["parameters"]["hook"] == "customer-kyc"
print("webhook: CustomWebHook customer-kyc")

verdict = next(m for m in flow if m["module"] == "util:SetVariables")
variables = {v["name"]: v["value"] for v in verdict["parameters"]["variables"]}
expected_vars = {
    "sanctions_matches": "{{length(2.data.matches)}}",
    "email_score": "{{ifempty(3.data.deliverabilityScore; 3.data.score)}}",
    "domain_score": "{{4.data.score}}",
    "ai_score": "{{6.data.score}}",
    "markdown_words": "{{5.data.wordCount}}",
}
assert set(variables) == set(expected_vars) | {"verdict"}, f"verdict variables {sorted(variables)}"
for k, v in expected_vars.items():
    assert variables[k] == v, f"variable {k}: {variables[k]!r} != {v!r}"
v = variables["verdict"]
for frag in ["length(2.data.matches) = 0",
             "ifempty(3.data.deliverabilityScore; 3.data.score) >= 50",
             "4.data.score >= 50", "6.data.score >= 50", '"PASS"', '"FAIL"']:
    assert frag in v, f"verdict formula missing {frag!r}"
print("verdict variables: 6 scalars, thresholds 50/50/50, deliverabilityScore fallback, PASS/FAIL")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the five demo-customer responses, then evaluate the
# scenario's own SetVariables formulas against them in Node and compare
# the stable fields with recipes/customer-kyc-sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/customer-kyc-sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const vars = wf.flow.find(m => m.module === "util:SetVariables").parameters.variables;

// Minimal Make-formula evaluator: supports only the constructs this
// scenario uses — if(), and(), length(), ifempty(), module refs
// (N.data.path), comparisons (=, !=, >=, <=, >, <), numbers, booleans
// and double-quoted strings. Anything else throws, so a future formula
// edit that outgrows the evaluator fails loudly instead of silently.
function splitTop(s, sep) {
  const parts = []; let depth = 0, inStr = false, cur = "";
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (!inStr) {
      if (c === "(") depth++;
      if (c === ")") depth--;
      if (c === sep && depth === 0) { parts.push(cur); cur = ""; continue; }
    }
    cur += c;
  }
  parts.push(cur);
  return parts;
}
function findTopOp(s) {
  let depth = 0, inStr = false;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (inStr) continue;
    if (c === "(") depth++;
    if (c === ")") depth--;
    if (depth === 0) {
      for (const op of [">=", "<=", "!=", "=", ">", "<"]) {
        if (s.startsWith(op, i)) return [i, op];
      }
    }
  }
  return null;
}
function evalExpr(expr, ctx) {
  const s = expr.trim();
  const opAt = findTopOp(s);
  if (opAt) {
    const [i, op] = opAt;
    const a = evalExpr(s.slice(0, i), ctx);
    const b = evalExpr(s.slice(i + op.length), ctx);
    if (op === "=") return JSON.stringify(a) === JSON.stringify(b);
    if (op === "!=") return JSON.stringify(a) !== JSON.stringify(b);
    if (op === ">=") return a >= b;
    if (op === "<=") return a <= b;
    if (op === ">") return a > b;
    if (op === "<") return a < b;
  }
  const fn = s.match(/^([a-z]+)\((.*)\)$/s);
  if (fn) {
    const args = splitTop(fn[2], ";").map(a => evalExpr(a, ctx));
    switch (fn[1]) {
      case "if": if (args.length !== 3) throw new Error("if() needs 3 args"); return args[0] ? args[1] : args[2];
      case "and": return args.every(Boolean);
      case "length": if (!Array.isArray(args[0]) && typeof args[0] !== "string") throw new Error("length() on non-array"); return args[0].length;
      case "ifempty": if (args.length !== 2) throw new Error("ifempty() needs 2 args"); return (args[0] === null || args[0] === undefined || args[0] === "") ? args[1] : args[0];
      default: throw new Error(`unsupported function ${fn[1]}()`);
    }
  }
  if (/^".*"$/.test(s)) return JSON.parse(s);
  if (/^-?\d+(\.\d+)?$/.test(s)) return Number(s);
  if (s === "true") return true;
  if (s === "false") return false;
  const ref = s.match(/^(\d+)\.data((?:\.[A-Za-z0-9_]+)+)$/);
  if (ref) {
    let v = ctx[Number(ref[1])];
    if (!v || v.data === undefined) throw new Error(`no data for module ${ref[1]}`);
    for (const k of ref[2].slice(1).split(".")) v = v.data[k];
    return v;
  }
  throw new Error(`cannot evaluate formula fragment: ${s}`);
}

const calls = [
  [2, "Screen Sanctions", "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/sanctions/screen?name=Alex%20Example"],
  [3, "Verify Email", "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/email/verify?email=hello%40cloudflare.com"],
  [4, "Audit Domain", "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/domain/audit?domain=cloudflare.com"],
  [5, "Fetch Markdown", "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/markdown?url=https%3A%2F%2Fwww.cloudflare.com"],
  [6, "Audit AI Readiness", "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/ai-audit?url=https%3A%2F%2Fwww.cloudflare.com"],
];
(async () => {
  const live = {};
  for (const [id, name, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-make/1.0" } });
    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
    live[id] = await r.json();
    console.log(`live ${name}: HTTP ${r.status}`);
  }
  const out = {};
  for (const { name, value } of vars) {
    const m = value.match(/^\{\{(.*)\}\}$/s);
    if (!m) throw new Error(`variable ${name}: value is not a {{formula}}`);
    out[name] = evalExpr(m[1], live);
  }
  console.log("verdict variables output:", JSON.stringify(out));
  const shared = ["verdict", "sanctions_matches", "email_score",
    "domain_score", "ai_score"];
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

# --- competitor-ai-benchmark scenario (same checks, nine-call chain) ---
# Fixed demo sites (no webhook-body params — the benchmark ranks a fixed
# set of rivals), so the structural check asserts the fixed demo URLs.
# Make has no arrays: the ranking is 9 per-site scalars + a `leader`
# variable whose nested-if formula implements the (ai_score, domain_score)
# lexicographic max (the evaluator has no `or`, so each "beats" test is
# a nested if: strictly-greater ai, else equal ai and strictly-greater
# domain). Per-site signal flags live only in the code recipes and n8n.
WF="$RECIPES_DIR/competitor-ai-benchmark-make.json"
[ -f "$WF" ] || { echo "FAIL: scenario missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/competitor-ai-benchmark.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

flow = wf["flow"]
modules = [m["module"] for m in flow]
expected = ["gateway:CustomWebHook"] + ["http:ActionSendData"] * 9 + ["util:SetVariables"]
assert modules == expected, f"module chain {modules} != {expected}"
ids = [m["id"] for m in flow]
assert ids == list(range(1, 12)), f"module ids {ids} != 1..11"
print("modules: 11 in chain order: webhook -> 9x HTTP -> SetVariables (Rank)")

http_mods = [m for m in flow if m["module"] == "http:ActionSendData"]
assert len(http_mods) == 9, f"expected 9 HTTP modules, got {len(http_mods)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
for m in http_mods:
    url = m["parameters"]["url"]
    assert m["parameters"]["method"] == "GET", f"module {m['id']}: not GET"
    assert m["parameters"].get("parseResponse") is True, f"module {m['id']}: parseResponse not true"
    mm = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)", url)
    assert mm, f"module {m['id']}: unexpected base/path in {url}"
    assert f'"{mm.group(3)}"' in py_paths, f"module {m['id']}: path {mm.group(3)} not called by the Python recipe"
    assert "www.cloudflare.com" in url or "www.akamai.com" in url or "www.fastly.com" in url or "cloudflare.com" in url or "akamai.com" in url or "fastly.com" in url, f"module {m['id']}: URL is not a demo site: {url}"
    print(f"  module {m['id']}: {mm.group(3)} on {mm.group(1).split('.')[0]} (fixed demo site)")

hook = next(m for m in flow if m["module"] == "gateway:CustomWebHook")
assert hook["parameters"]["hook"] == "competitor-ai-benchmark"
print("webhook: CustomWebHook competitor-ai-benchmark")

rank = next(m for m in flow if m["module"] == "util:SetVariables")
variables = {v["name"]: v["value"] for v in rank["parameters"]["variables"]}
expected_vars = {
    "ai_score_cloudflare": "{{2.data.score}}",
    "domain_score_cloudflare": "{{3.data.score}}",
    "markdown_words_cloudflare": "{{4.data.wordCount}}",
    "ai_score_akamai": "{{5.data.score}}",
    "domain_score_akamai": "{{6.data.score}}",
    "markdown_words_akamai": "{{7.data.wordCount}}",
    "ai_score_fastly": "{{8.data.score}}",
    "domain_score_fastly": "{{9.data.score}}",
    "markdown_words_fastly": "{{10.data.wordCount}}",
    "verdict": '{{"PASS"}}',
}
assert set(variables) == set(expected_vars) | {"leader"}, f"rank variables {sorted(variables)}"
for k, v in expected_vars.items():
    assert variables[k] == v, f"variable {k}: {variables[k]!r} != {v!r}"
v = variables["leader"]
for frag in ["2.data.score > 5.data.score", "2.data.score = 5.data.score",
             "3.data.score > 6.data.score", "2.data.score > 8.data.score",
             "3.data.score > 9.data.score", "5.data.score > 8.data.score",
             "6.data.score > 9.data.score",
             '"cloudflare.com"', '"akamai.com"', '"fastly.com"']:
    assert frag in v, f"leader formula missing {frag!r}"
print("rank variables: 9 per-site scalars + leader (tie-break nested-ifs) + verdict PASS")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the nine demo-site responses, then evaluate the
# scenario's own SetVariables formulas against them in Node and compare
# the leader + per-site scores with
# recipes/competitor-ai-benchmark-sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/competitor-ai-benchmark-sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const vars = wf.flow.find(m => m.module === "util:SetVariables").parameters.variables;

// Minimal Make-formula evaluator: supports only the constructs this
// scenario uses — if(), and(), length(), ifempty(), module refs
// (N.data.path), comparisons (=, !=, >=, <=, >, <), numbers, booleans
// and double-quoted strings. Anything else throws, so a future formula
// edit that outgrows the evaluator fails loudly instead of silently.
function splitTop(s, sep) {
  const parts = []; let depth = 0, inStr = false, cur = "";
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (!inStr) {
      if (c === "(") depth++;
      if (c === ")") depth--;
      if (c === sep && depth === 0) { parts.push(cur); cur = ""; continue; }
    }
    cur += c;
  }
  parts.push(cur);
  return parts;
}
function findTopOp(s) {
  let depth = 0, inStr = false;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (inStr) continue;
    if (c === "(") depth++;
    if (c === ")") depth--;
    if (depth === 0) {
      for (const op of [">=", "<=", "!=", "=", ">", "<"]) {
        if (s.startsWith(op, i)) return [i, op];
      }
    }
  }
  return null;
}
function evalExpr(expr, ctx) {
  const s = expr.trim();
  const opAt = findTopOp(s);
  if (opAt) {
    const [i, op] = opAt;
    const a = evalExpr(s.slice(0, i), ctx);
    const b = evalExpr(s.slice(i + op.length), ctx);
    if (op === "=") return JSON.stringify(a) === JSON.stringify(b);
    if (op === "!=") return JSON.stringify(a) !== JSON.stringify(b);
    if (op === ">=") return a >= b;
    if (op === "<=") return a <= b;
    if (op === ">") return a > b;
    if (op === "<") return a < b;
  }
  const fn = s.match(/^([a-z]+)\((.*)\)$/s);
  if (fn) {
    const args = splitTop(fn[2], ";").map(a => evalExpr(a, ctx));
    switch (fn[1]) {
      case "if": if (args.length !== 3) throw new Error("if() needs 3 args"); return args[0] ? args[1] : args[2];
      case "and": return args.every(Boolean);
      case "length": if (!Array.isArray(args[0]) && typeof args[0] !== "string") throw new Error("length() on non-array"); return args[0].length;
      case "ifempty": if (args.length !== 2) throw new Error("ifempty() needs 2 args"); return (args[0] === null || args[0] === undefined || args[0] === "") ? args[1] : args[0];
      default: throw new Error(`unsupported function ${fn[1]}()`);
    }
  }
  if (/^".*"$/.test(s)) return JSON.parse(s);
  if (/^-?\d+(\.\d+)?$/.test(s)) return Number(s);
  if (s === "true") return true;
  if (s === "false") return false;
  const ref = s.match(/^(\d+)\.data((?:\.[A-Za-z0-9_]+)+)$/);
  if (ref) {
    let v = ctx[Number(ref[1])];
    if (!v || v.data === undefined) throw new Error(`no data for module ${ref[1]}`);
    for (const k of ref[2].slice(1).split(".")) v = v.data[k];
    return v;
  }
  throw new Error(`cannot evaluate formula fragment: ${s}`);
}

const WM = "https://omnilert-web-markdown-api.yazduniaca.workers.dev";
const DT = "https://omnilert-domain-trust-api.yazduniaca.workers.dev";
const calls = [];
for (const [site, id3, domain, url] of [["Cloudflare", 2, "cloudflare.com", "https://www.cloudflare.com"], ["Akamai", 5, "akamai.com", "https://www.akamai.com"], ["Fastly", 8, "fastly.com", "https://www.fastly.com"]]) {
  const enc = encodeURIComponent(url);
  calls.push([id3, `Audit AI ${site}`, `${WM}/v1/ai-audit?url=${enc}`]);
  calls.push([id3 + 1, `Audit Domain ${site}`, `${DT}/v1/domain/audit?domain=${domain}`]);
  calls.push([id3 + 2, `Fetch Markdown ${site}`, `${WM}/v1/markdown?url=${enc}`]);
}
(async () => {
  const live = {};
  for (const [id, name, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-make/1.0" } });
    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
    live[id] = await r.json();
    console.log(`live ${name}: HTTP ${r.status}`);
  }
  const out = {};
  for (const { name, value } of vars) {
    const m = value.match(/^\{\{(.*)\}\}$/s);
    if (!m) throw new Error(`variable ${name}: value is not a {{formula}}`);
    out[name] = evalExpr(m[1], live);
  }
  console.log("rank variables output:", JSON.stringify(out));
  if (out.verdict !== sample.verdict) throw new Error(`verdict ${out.verdict} != ${sample.verdict}`);
  if (out.leader !== sample.leader) throw new Error(`leader ${out.leader} != ${sample.leader}`);
  for (const entry of sample.ranking) {
    const slug = entry.domain.split(".")[0];
    for (const k of ["ai_score", "domain_score"]) {
      const v = out[`${k}_${slug}`];
      if (v !== entry[k]) throw new Error(`${k}_${slug}: rank ${JSON.stringify(v)} != sample ${JSON.stringify(entry[k])}`);
    }
    const mw = out[`markdown_words_${slug}`];
    if (!(Number.isInteger(mw) && mw > 0)) throw new Error(`markdown_words_${slug} not a positive int: ${JSON.stringify(mw)}`);
  }
  console.log("rank output matches recipes/competitor-ai-benchmark-sample-output.json on all stable fields (leader " + out.leader + "); markdown_words positive ints (informational)");
})().catch(e => { console.error("FAIL:", e.message); process.exit(1); });
NODEEOF
  [ $? -ne 0 ] && FAIL=1
fi

# --- prospect-domain-audit scenario (same checks, twelve-call chain) ---
# Fixed demo prospects (no webhook-body params — the recipe qualifies a
# fixed prospect list), so the structural check asserts the fixed demo
# URLs. Make has no arrays: the qualification is 15 per-prospect
# scalars + 3 `qualified_*` booleans + a `leader` variable whose
# nested-if formula implements the (ai_score, domain_score)
# lexicographic max (the evaluator has no `or`, so each "beats" test is
# a nested if: strictly-greater ai, else equal ai and strictly-greater
# domain). Per-prospect signal flags live only in the code recipes
# and n8n.
WF="$RECIPES_DIR/prospect-domain-audit-make.json"
[ -f "$WF" ] || { echo "FAIL: scenario missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/prospect-domain-audit.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

flow = wf["flow"]
modules = [m["module"] for m in flow]
expected = ["gateway:CustomWebHook"] + ["http:ActionSendData"] * 12 + ["util:SetVariables"]
assert modules == expected, f"module chain {modules} != {expected}"
ids = [m["id"] for m in flow]
assert ids == list(range(1, 15)), f"module ids {ids} != 1..14"
print("modules: 14 in chain order: webhook -> 12x HTTP -> SetVariables (Qualify)")

http_mods = [m for m in flow if m["module"] == "http:ActionSendData"]
assert len(http_mods) == 12, f"expected 12 HTTP modules, got {len(http_mods)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
for m in http_mods:
    url = m["parameters"]["url"]
    assert m["parameters"]["method"] == "GET", f"module {m['id']}: not GET"
    assert m["parameters"].get("parseResponse") is True, f"module {m['id']}: parseResponse not true"
    mm = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)", url)
    assert mm, f"module {m['id']}: unexpected base/path in {url}"
    assert f'"{mm.group(3)}"' in py_paths, f"module {m['id']}: path {mm.group(3)} not called by the Python recipe"
    assert "www.stripe.com" in url or "www.shopify.com" in url or "www.zoom.us" in url or "stripe.com" in url or "shopify.com" in url or "zoom.us" in url, f"module {m['id']}: URL is not a demo prospect: {url}"
    print(f"  module {m['id']}: {mm.group(3)} on {mm.group(1).split('.')[0]} (fixed demo prospect)")

hook = next(m for m in flow if m["module"] == "gateway:CustomWebHook")
assert hook["parameters"]["hook"] == "prospect-domain-audit"
print("webhook: CustomWebHook prospect-domain-audit")

qualify = next(m for m in flow if m["module"] == "util:SetVariables")
variables = {v["name"]: v["value"] for v in qualify["parameters"]["variables"]}
expected_vars = {
    "email_score_stripe": "{{ifempty(2.data.deliverabilityScore; 2.data.score)}}",
    "domain_score_stripe": "{{3.data.score}}",
    "ai_score_stripe": "{{4.data.score}}",
    "markdown_words_stripe": "{{5.data.wordCount}}",
    "qualified_stripe": "{{and(ifempty(2.data.deliverabilityScore; 2.data.score) >= 50; 3.data.score >= 50; 4.data.score >= 50)}}",
    "email_score_shopify": "{{ifempty(6.data.deliverabilityScore; 6.data.score)}}",
    "domain_score_shopify": "{{7.data.score}}",
    "ai_score_shopify": "{{8.data.score}}",
    "markdown_words_shopify": "{{9.data.wordCount}}",
    "qualified_shopify": "{{and(ifempty(6.data.deliverabilityScore; 6.data.score) >= 50; 7.data.score >= 50; 8.data.score >= 50)}}",
    "email_score_zoom": "{{ifempty(10.data.deliverabilityScore; 10.data.score)}}",
    "domain_score_zoom": "{{11.data.score}}",
    "ai_score_zoom": "{{12.data.score}}",
    "markdown_words_zoom": "{{13.data.wordCount}}",
    "qualified_zoom": "{{and(ifempty(10.data.deliverabilityScore; 10.data.score) >= 50; 11.data.score >= 50; 12.data.score >= 50)}}",
    "verdict": '{{if(and(ifempty(2.data.deliverabilityScore; 2.data.score) >= 50; 3.data.score >= 50; 4.data.score >= 50; ifempty(6.data.deliverabilityScore; 6.data.score) >= 50; 7.data.score >= 50; 8.data.score >= 50; ifempty(10.data.deliverabilityScore; 10.data.score) >= 50; 11.data.score >= 50; 12.data.score >= 50); "PASS"; "FAIL")}}',
}
assert set(variables) == set(expected_vars) | {"leader"}, f"qualify variables {sorted(variables)}"
for k, v in expected_vars.items():
    assert variables[k] == v, f"variable {k}: {variables[k]!r} != {v!r}"
v = variables["leader"]
for frag in ["4.data.score > 8.data.score", "4.data.score = 8.data.score",
             "3.data.score > 7.data.score", "4.data.score > 12.data.score",
             "4.data.score = 12.data.score", "3.data.score > 11.data.score",
             "8.data.score > 12.data.score", "8.data.score = 12.data.score",
             "7.data.score > 11.data.score",
             '"stripe.com"', '"shopify.com"', '"zoom.us"']:
    assert frag in v, f"leader formula missing {frag!r}"
print("qualify variables: 15 per-prospect scalars + 3 qualified booleans + leader (tie-break nested-ifs) + verdict PASS/FAIL")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the twelve demo-prospect responses, then evaluate the
# scenario's own SetVariables formulas against them in Node and compare
# the leader + per-prospect scores with
# recipes/prospect-domain-audit-sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/prospect-domain-audit-sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const vars = wf.flow.find(m => m.module === "util:SetVariables").parameters.variables;

// Minimal Make-formula evaluator: supports only the constructs this
// scenario uses — if(), and(), length(), ifempty(), module refs
// (N.data.path), comparisons (=, !=, >=, <=, >, <), numbers, booleans
// and double-quoted strings. Anything else throws, so a future formula
// edit that outgrows the evaluator fails loudly instead of silently.
function splitTop(s, sep) {
  const parts = []; let depth = 0, inStr = false, cur = "";
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (!inStr) {
      if (c === "(") depth++;
      if (c === ")") depth--;
      if (c === sep && depth === 0) { parts.push(cur); cur = ""; continue; }
    }
    cur += c;
  }
  parts.push(cur);
  return parts;
}
function findTopOp(s) {
  let depth = 0, inStr = false;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (inStr) continue;
    if (c === "(") depth++;
    if (c === ")") depth--;
    if (depth === 0) {
      for (const op of [">=", "<=", "!=", "=", ">", "<"]) {
        if (s.startsWith(op, i)) return [i, op];
      }
    }
  }
  return null;
}
function evalExpr(expr, ctx) {
  const s = expr.trim();
  const opAt = findTopOp(s);
  if (opAt) {
    const [i, op] = opAt;
    const a = evalExpr(s.slice(0, i), ctx);
    const b = evalExpr(s.slice(i + op.length), ctx);
    if (op === "=") return JSON.stringify(a) === JSON.stringify(b);
    if (op === "!=") return JSON.stringify(a) !== JSON.stringify(b);
    if (op === ">=") return a >= b;
    if (op === "<=") return a <= b;
    if (op === ">") return a > b;
    if (op === "<") return a < b;
  }
  const fn = s.match(/^([a-z]+)\((.*)\)$/s);
  if (fn) {
    const args = splitTop(fn[2], ";").map(a => evalExpr(a, ctx));
    switch (fn[1]) {
      case "if": if (args.length !== 3) throw new Error("if() needs 3 args"); return args[0] ? args[1] : args[2];
      case "and": return args.every(Boolean);
      case "length": if (!Array.isArray(args[0]) && typeof args[0] !== "string") throw new Error("length() on non-array"); return args[0].length;
      case "ifempty": if (args.length !== 2) throw new Error("ifempty() needs 2 args"); return (args[0] === null || args[0] === undefined || args[0] === "") ? args[1] : args[0];
      default: throw new Error(`unsupported function ${fn[1]}()`);
    }
  }
  if (/^".*"$/.test(s)) return JSON.parse(s);
  if (/^-?\d+(\.\d+)?$/.test(s)) return Number(s);
  if (s === "true") return true;
  if (s === "false") return false;
  const ref = s.match(/^(\d+)\.data((?:\.[A-Za-z0-9_]+)+)$/);
  if (ref) {
    let v = ctx[Number(ref[1])];
    if (!v || v.data === undefined) throw new Error(`no data for module ${ref[1]}`);
    for (const k of ref[2].slice(1).split(".")) v = v.data[k];
    return v;
  }
  throw new Error(`cannot evaluate formula fragment: ${s}`);
}

const DT = "https://omnilert-domain-trust-api.yazduniaca.workers.dev";
const WM = "https://omnilert-web-markdown-api.yazduniaca.workers.dev";
const calls = [];
for (const [site, id4, domain, url, email] of [["Stripe", 2, "stripe.com", "https://www.stripe.com", "hello@stripe.com"], ["Shopify", 6, "shopify.com", "https://www.shopify.com", "hello@shopify.com"], ["Zoom", 10, "zoom.us", "https://www.zoom.us", "hello@zoom.us"]]) {
  const enc = encodeURIComponent(url);
  calls.push([id4, `Verify Email ${site}`, `${DT}/v1/email/verify?email=${encodeURIComponent(email)}`]);
  calls.push([id4 + 1, `Audit Domain ${site}`, `${DT}/v1/domain/audit?domain=${domain}`]);
  calls.push([id4 + 2, `Audit AI ${site}`, `${WM}/v1/ai-audit?url=${enc}`]);
  calls.push([id4 + 3, `Fetch Markdown ${site}`, `${WM}/v1/markdown?url=${enc}`]);
}
(async () => {
  const live = {};
  for (const [id, name, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-make/1.0" } });
    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
    live[id] = await r.json();
    console.log(`live ${name}: HTTP ${r.status}`);
  }
  const out = {};
  for (const { name, value } of vars) {
    const m = value.match(/^\{\{(.*)\}\}$/s);
    if (!m) throw new Error(`variable ${name}: value is not a {{formula}}`);
    out[name] = evalExpr(m[1], live);
  }
  console.log("qualify variables output:", JSON.stringify(out));
  if (out.verdict !== sample.verdict) throw new Error(`verdict ${out.verdict} != ${sample.verdict}`);
  if (out.leader !== sample.leader) throw new Error(`leader ${out.leader} != ${sample.leader}`);
  for (const entry of sample.prospects) {
    const slug = entry.domain.split(".")[0];
    for (const k of ["email_score", "domain_score", "ai_score", "qualified"]) {
      const v = out[`${k}_${slug}`];
      if (v !== entry[k]) throw new Error(`${k}_${slug}: qualify ${JSON.stringify(v)} != sample ${JSON.stringify(entry[k])}`);
    }
    const mw = out[`markdown_words_${slug}`];
    if (!(Number.isInteger(mw) && mw > 0)) throw new Error(`markdown_words_${slug} not a positive int: ${JSON.stringify(mw)}`);
  }
  console.log("qualify output matches recipes/prospect-domain-audit-sample-output.json on all stable fields (leader " + out.leader + "); markdown_words positive ints (informational)");
})().catch(e => { console.error("FAIL:", e.message); process.exit(1); });
NODEEOF
  [ $? -ne 0 ] && FAIL=1
fi

# --- batch-sanctions-screen scenario (same checks, five-call chain) ---
# Fixed demo watchlist (no webhook-body params — the recipe screens a
# fixed list of names), so the structural check asserts the fixed demo
# URLs. Make has no arrays: the screening is 10 per-name scalars
# (match_count + status per name) + a `verdict` variable whose `and`
# implements "FAIL when any name has a match". The top_match objects
# and the failed_checks list live only in the code recipes and n8n.
WF="$RECIPES_DIR/batch-sanctions-screen-make.json"
[ -f "$WF" ] || { echo "FAIL: scenario missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/batch-sanctions-screen.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

flow = wf["flow"]
modules = [m["module"] for m in flow]
expected = ["gateway:CustomWebHook"] + ["http:ActionSendData"] * 5 + ["util:SetVariables"]
assert modules == expected, f"module chain {modules} != {expected}"
ids = [m["id"] for m in flow]
assert ids == list(range(1, 8)), f"module ids {ids} != 1..7"
print("modules: 7 in chain order: webhook -> 5x HTTP -> SetVariables (Verdict)")

http_mods = [m for m in flow if m["module"] == "http:ActionSendData"]
assert len(http_mods) == 5, f"expected 5 HTTP modules, got {len(http_mods)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
for m in http_mods:
    url = m["parameters"]["url"]
    assert m["parameters"]["method"] == "GET", f"module {m['id']}: not GET"
    assert m["parameters"].get("parseResponse") is True, f"module {m['id']}: parseResponse not true"
    mm = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)", url)
    assert mm, f"module {m['id']}: unexpected base/path in {url}"
    assert f'"{mm.group(3)}"' in py_paths, f"module {m['id']}: path {mm.group(3)} not called by the Python recipe"
    assert any(n in url for n in
               ["Vladimir%20Putin", "Saddam%20Hussein", "Sundar%20Pichai",
                "Satya%20Nadella", "Ada%20Lovelace"]), f"module {m['id']}: URL is not a demo name: {url}"
    print(f"  module {m['id']}: {mm.group(3)} on {mm.group(1).split('.')[0]} (fixed demo name)")
print("http modules: 5, all on live bases, paths match the Python recipe")

hook = next(m for m in flow if m["module"] == "gateway:CustomWebHook")
assert hook["parameters"]["hook"] == "batch-sanctions-screen"
print("webhook: CustomWebHook batch-sanctions-screen")

verdict = next(m for m in flow if m["module"] == "util:SetVariables")
variables = {v["name"]: v["value"] for v in verdict["parameters"]["variables"]}
expected_vars = {}
for mid, slug in [(2, "putin"), (3, "hussein"), (4, "pichai"),
                  (5, "nadella"), (6, "lovelace")]:
    expected_vars[f"match_count_{slug}"] = f"{{{{length({mid}.data.matches)}}}}"
    expected_vars[f"status_{slug}"] = f'{{{{if(length({mid}.data.matches) > 0; "FLAG"; "CLEAR")}}}}'
expected_vars["verdict"] = '{{if(and(length(2.data.matches) = 0; length(3.data.matches) = 0; length(4.data.matches) = 0; length(5.data.matches) = 0; length(6.data.matches) = 0); "PASS"; "FAIL")}}'
assert set(variables) == set(expected_vars), f"verdict variables {sorted(variables)}"
for k, v in expected_vars.items():
    assert variables[k] == v, f"variable {k}: {variables[k]!r} != {v!r}"
print("verdict variables: 10 per-name scalars (match_count + status) + verdict PASS/FAIL (FAIL when any match)")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the five demo-name responses, then evaluate the
# scenario's own SetVariables formulas against them in Node and compare
# the per-name match counts + statuses + verdict with
# recipes/batch-sanctions-screen-sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/batch-sanctions-screen-sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const vars = wf.flow.find(m => m.module === "util:SetVariables").parameters.variables;

// Minimal Make-formula evaluator: supports only the constructs this
// scenario uses — if(), and(), length(), ifempty(), module refs
// (N.data.path), comparisons (=, !=, >=, <=, >, <), numbers, booleans
// and double-quoted strings. Anything else throws, so a future formula
// edit that outgrows the evaluator fails loudly instead of silently.
function splitTop(s, sep) {
  const parts = []; let depth = 0, inStr = false, cur = "";
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (!inStr) {
      if (c === "(") depth++;
      if (c === ")") depth--;
      if (c === sep && depth === 0) { parts.push(cur); cur = ""; continue; }
    }
    cur += c;
  }
  parts.push(cur);
  return parts;
}
function findTopOp(s) {
  let depth = 0, inStr = false;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (inStr) continue;
    if (c === "(") depth++;
    if (c === ")") depth--;
    if (depth === 0) {
      for (const op of [">=", "<=", "!=", "=", ">", "<"]) {
        if (s.startsWith(op, i)) return [i, op];
      }
    }
  }
  return null;
}
function evalExpr(expr, ctx) {
  const s = expr.trim();
  const opAt = findTopOp(s);
  if (opAt) {
    const [i, op] = opAt;
    const a = evalExpr(s.slice(0, i), ctx);
    const b = evalExpr(s.slice(i + op.length), ctx);
    if (op === "=") return JSON.stringify(a) === JSON.stringify(b);
    if (op === "!=") return JSON.stringify(a) !== JSON.stringify(b);
    if (op === ">=") return a >= b;
    if (op === "<=") return a <= b;
    if (op === ">") return a > b;
    if (op === "<") return a < b;
  }
  const fn = s.match(/^([a-z]+)\((.*)\)$/s);
  if (fn) {
    const args = splitTop(fn[2], ";").map(a => evalExpr(a, ctx));
    switch (fn[1]) {
      case "if": if (args.length !== 3) throw new Error("if() needs 3 args"); return args[0] ? args[1] : args[2];
      case "and": return args.every(Boolean);
      case "length": if (!Array.isArray(args[0]) && typeof args[0] !== "string") throw new Error("length() on non-array"); return args[0].length;
      case "ifempty": if (args.length !== 2) throw new Error("ifempty() needs 2 args"); return (args[0] === null || args[0] === undefined || args[0] === "") ? args[1] : args[0];
      default: throw new Error(`unsupported function ${fn[1]}()`);
    }
  }
  if (/^".*"$/.test(s)) return JSON.parse(s);
  if (/^-?\d+(\.\d+)?$/.test(s)) return Number(s);
  if (s === "true") return true;
  if (s === "false") return false;
  const ref = s.match(/^(\d+)\.data((?:\.[A-Za-z0-9_]+)+)$/);
  if (ref) {
    let v = ctx[Number(ref[1])];
    if (!v || v.data === undefined) throw new Error(`no data for module ${ref[1]}`);
    for (const k of ref[2].slice(1).split(".")) v = v.data[k];
    return v;
  }
  throw new Error(`cannot evaluate formula fragment: ${s}`);
}

const C = "https://omnilert-compliance-api.yazduniaca.workers.dev";
const calls = [];
for (const [id, name] of [[2, "Vladimir Putin"], [3, "Saddam Hussein"], [4, "Sundar Pichai"], [5, "Satya Nadella"], [6, "Ada Lovelace"]]) {
  calls.push([id, name, `${C}/v1/sanctions/screen?name=${encodeURIComponent(name)}`]);
}
(async () => {
  const live = {};
  for (const [id, name, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-make/1.0" } });
    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
    live[id] = await r.json();
    console.log(`live ${name}: HTTP ${r.status}`);
  }
  const out = {};
  for (const { name, value } of vars) {
    const m = value.match(/^\{\{(.*)\}\}$/s);
    if (!m) throw new Error(`variable ${name}: value is not a {{formula}}`);
    out[name] = evalExpr(m[1], live);
  }
  console.log("verdict variables output:", JSON.stringify(out));
  if (out.verdict !== sample.verdict) throw new Error(`verdict ${out.verdict} != ${sample.verdict}`);
  const slugs = ["putin", "hussein", "pichai", "nadella", "lovelace"];
  for (let i = 0; i < sample.results.length; i++) {
    const entry = sample.results[i], slug = slugs[i];
    if (out[`match_count_${slug}`] !== entry.match_count) throw new Error(`match_count_${slug}: verdict ${JSON.stringify(out[`match_count_${slug}`])} != sample ${JSON.stringify(entry.match_count)}`);
    if (out[`status_${slug}`] !== entry.status) throw new Error(`status_${slug}: verdict ${JSON.stringify(out[`status_${slug}`])} != sample ${JSON.stringify(entry.status)}`);
  }
  console.log("verdict output matches recipes/batch-sanctions-screen-sample-output.json on all stable fields (verdict FAIL, flagged 2)");
})().catch(e => { console.error("FAIL:", e.message); process.exit(1); });
NODEEOF
  [ $? -ne 0 ] && FAIL=1
fi

# --- batch-vat-iban-validation scenario (same checks, ten-call chain) ---
# Fixed demo list (no webhook-body params — the recipe validates a fixed
# list of supplier payment details), so the structural check asserts the
# fixed demo URLs. Make has no arrays: the validation is 15 per-entry
# scalars (vat_valid + iban_valid + status per entry) + a `verdict`
# variable whose `and` implements "FAIL when any entry is invalid".
# The vat_company values, iban_reason strings and the failed_checks
# list live only in the code recipes and n8n.
WF="$RECIPES_DIR/batch-vat-iban-validation-make.json"
[ -f "$WF" ] || { echo "FAIL: scenario missing: $WF"; exit 1; }

python3 - "$WF" "$RECIPES_DIR/batch-vat-iban-validation.py" <<'PYEOF'
import json, re, sys
wf = json.load(open(sys.argv[1]))
py = open(sys.argv[2]).read()

flow = wf["flow"]
modules = [m["module"] for m in flow]
expected = ["gateway:CustomWebHook"] + ["http:ActionSendData"] * 10 + ["util:SetVariables"]
assert modules == expected, f"module chain {modules} != {expected}"
ids = [m["id"] for m in flow]
assert ids == list(range(1, 13)), f"module ids {ids} != 1..12"
print("modules: 12 in chain order: webhook -> 10x HTTP -> SetVariables (Verdict)")

http_mods = [m for m in flow if m["module"] == "http:ActionSendData"]
assert len(http_mods) == 10, f"expected 10 HTTP modules, got {len(http_mods)}"
py_paths = set(re.findall(r'"/v1/[^"]+"', py))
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
for m in http_mods:
    url = m["parameters"]["url"]
    assert m["parameters"]["method"] == "GET", f"module {m['id']}: not GET"
    assert m["parameters"].get("parseResponse") is True, f"module {m['id']}: parseResponse not true"
    mm = re.match(r"(https://omnilert-(compliance|domain-trust|web-markdown)-api\.yazduniaca\.workers\.dev)(/v1/[^?]+)(\?.*)?$", url)
    assert mm, f"module {m['id']}: unexpected base/path in {url}"
    assert f'"{mm.group(3)}"' in py_paths, f"module {m['id']}: path {mm.group(3)} not called by the Python recipe"
    seen_urls.append(mm.group(3) + (mm.group(4) or ""))
    print(f"  module {m['id']}: {mm.group(3)} on {mm.group(1).split('.')[0]} (fixed demo value)")
assert sorted(seen_urls) == sorted(expected_urls), f"demo URLs {sorted(seen_urls)} != {sorted(expected_urls)}"
print("http modules: 10, all on live bases, paths match the Python recipe, demo URLs exact")

hook = next(m for m in flow if m["module"] == "gateway:CustomWebHook")
assert hook["parameters"]["hook"] == "batch-vat-iban-validation"
print("webhook: CustomWebHook batch-vat-iban-validation")

verdict = next(m for m in flow if m["module"] == "util:SetVariables")
variables = {v["name"]: v["value"] for v in verdict["parameters"]["variables"]}
expected_vars = {}
for (vat_id, iban_id, slug) in [(2, 3, "eur"), (4, 5, "gbp"), (6, 7, "de"),
                                (8, 9, "typo"), (10, 11, "short")]:
    expected_vars[f"vat_valid_{slug}"] = f"{{{{{vat_id}.data.valid}}}}"
    expected_vars[f"iban_valid_{slug}"] = f"{{{{{iban_id}.data.valid}}}}"
    expected_vars[f"status_{slug}"] = f'{{{{if(and({vat_id}.data.valid; {iban_id}.data.valid); "VALID"; "INVALID")}}}}'
expected_vars["verdict"] = '{{if(and(2.data.valid; 3.data.valid; 4.data.valid; 5.data.valid; 6.data.valid; 7.data.valid; 8.data.valid; 9.data.valid; 10.data.valid; 11.data.valid); "PASS"; "FAIL")}}'
assert set(variables) == set(expected_vars), f"verdict variables {sorted(variables)}"
for k, v in expected_vars.items():
    assert variables[k] == v, f"variable {k}: {variables[k]!r} != {v!r}"
print("verdict variables: 15 per-entry scalars (vat_valid + iban_valid + status) + verdict PASS/FAIL (FAIL when any entry invalid)")
PYEOF
[ $? -ne 0 ] && FAIL=1

# Live run: fetch the ten demo responses, then evaluate the scenario's
# own SetVariables formulas against them in Node and compare the
# per-entry vat/iban validity + statuses + verdict with
# recipes/batch-vat-iban-validation-sample-output.json.
if [ $FAIL -eq 0 ]; then
node - "$WF" "$RECIPES_DIR/batch-vat-iban-validation-sample-output.json" <<'NODEEOF'
const fs = require("fs");
const wf = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const sample = JSON.parse(fs.readFileSync(process.argv[3], "utf8"));
const vars = wf.flow.find(m => m.module === "util:SetVariables").parameters.variables;

// Minimal Make-formula evaluator: supports only the constructs this
// scenario uses — if(), and(), length(), ifempty(), module refs
// (N.data.path), comparisons (=, !=, >=, <=, >, <), numbers, booleans
// and double-quoted strings. Anything else throws, so a future formula
// edit that outgrows the evaluator fails loudly instead of silently.
function splitTop(s, sep) {
  const parts = []; let depth = 0, inStr = false, cur = "";
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (!inStr) {
      if (c === "(") depth++;
      if (c === ")") depth--;
      if (c === sep && depth === 0) { parts.push(cur); cur = ""; continue; }
    }
    cur += c;
  }
  parts.push(cur);
  return parts;
}
function findTopOp(s) {
  let depth = 0, inStr = false;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"' && s[i - 1] !== "\\") inStr = !inStr;
    if (inStr) continue;
    if (c === "(") depth++;
    if (c === ")") depth--;
    if (depth === 0) {
      for (const op of [">=", "<=", "!=", "=", ">", "<"]) {
        if (s.startsWith(op, i)) return [i, op];
      }
    }
  }
  return null;
}
function evalExpr(expr, ctx) {
  const s = expr.trim();
  const opAt = findTopOp(s);
  if (opAt) {
    const [i, op] = opAt;
    const a = evalExpr(s.slice(0, i), ctx);
    const b = evalExpr(s.slice(i + op.length), ctx);
    if (op === "=") return JSON.stringify(a) === JSON.stringify(b);
    if (op === "!=") return JSON.stringify(a) !== JSON.stringify(b);
    if (op === ">=") return a >= b;
    if (op === "<=") return a <= b;
    if (op === ">") return a > b;
    if (op === "<") return a < b;
  }
  const fn = s.match(/^([a-z]+)\((.*)\)$/s);
  if (fn) {
    const args = splitTop(fn[2], ";").map(a => evalExpr(a, ctx));
    switch (fn[1]) {
      case "if": if (args.length !== 3) throw new Error("if() needs 3 args"); return args[0] ? args[1] : args[2];
      case "and": return args.every(Boolean);
      case "length": if (!Array.isArray(args[0]) && typeof args[0] !== "string") throw new Error("length() on non-array"); return args[0].length;
      case "ifempty": if (args.length !== 2) throw new Error("ifempty() needs 2 args"); return (args[0] === null || args[0] === undefined || args[0] === "") ? args[1] : args[0];
      default: throw new Error(`unsupported function ${fn[1]}()`);
    }
  }
  if (/^".*"$/.test(s)) return JSON.parse(s);
  if (/^-?\d+(\.\d+)?$/.test(s)) return Number(s);
  if (s === "true") return true;
  if (s === "false") return false;
  const ref = s.match(/^(\d+)\.data((?:\.[A-Za-z0-9_]+)+)$/);
  if (ref) {
    let v = ctx[Number(ref[1])];
    if (!v || v.data === undefined) throw new Error(`no data for module ${ref[1]}`);
    for (const k of ref[2].slice(1).split(".")) v = v.data[k];
    return v;
  }
  throw new Error(`cannot evaluate formula fragment: ${s}`);
}

const C = "https://omnilert-compliance-api.yazduniaca.workers.dev";
const calls = [];
for (const [id, path] of [
  [2, "/v1/vat/validate?vatNumber=IE6388047V"],
  [3, "/v1/iban/validate?iban=DE89370400440532013000"],
  [4, "/v1/vat/validate?vatNumber=IE6388047V"],
  [5, "/v1/iban/validate?iban=GB29NWBK60161331926819"],
  [6, "/v1/vat/validate?vatNumber=DE136695976"],
  [7, "/v1/iban/validate?iban=FR1420041010050500013M02606"],
  [8, "/v1/vat/validate?vatNumber=IE6388047V"],
  [9, "/v1/iban/validate?iban=DE89370400440532013001"],
  [10, "/v1/vat/validate?vatNumber=FR40303265045"],
  [11, "/v1/iban/validate?iban=DE8937040044053201300"],
]) {
  calls.push([id, `${C}${path}`]);
}
(async () => {
  const live = {};
  for (const [id, url] of calls) {
    const r = await fetch(url, { headers: { "User-Agent": "OmniLertLab-verify-make/1.0" } });
    if (!r.ok) throw new Error(`module ${id}: HTTP ${r.status}`);
    live[id] = await r.json();
    console.log(`live module ${id}: HTTP ${r.status}`);
  }
  const out = {};
  for (const { name, value } of vars) {
    const m = value.match(/^\{\{(.*)\}\}$/s);
    if (!m) throw new Error(`variable ${name}: value is not a {{formula}}`);
    out[name] = evalExpr(m[1], live);
  }
  console.log("verdict variables output:", JSON.stringify(out));
  if (out.verdict !== sample.verdict) throw new Error(`verdict ${out.verdict} != ${sample.verdict}`);
  const slugs = ["eur", "gbp", "de", "typo", "short"];
  for (let i = 0; i < sample.results.length; i++) {
    const entry = sample.results[i], slug = slugs[i];
    if (out[`vat_valid_${slug}`] !== entry.vat_valid) throw new Error(`vat_valid_${slug}: verdict ${JSON.stringify(out[`vat_valid_${slug}`])} != sample ${JSON.stringify(entry.vat_valid)}`);
    if (out[`iban_valid_${slug}`] !== entry.iban_valid) throw new Error(`iban_valid_${slug}: verdict ${JSON.stringify(out[`iban_valid_${slug}`])} != sample ${JSON.stringify(entry.iban_valid)}`);
    if (out[`status_${slug}`] !== entry.status) throw new Error(`status_${slug}: verdict ${JSON.stringify(out[`status_${slug}`])} != sample ${JSON.stringify(entry.status)}`);
  }
  console.log("verdict output matches recipes/batch-vat-iban-validation-sample-output.json on all stable fields (verdict FAIL, valid 2, invalid 3)");
})().catch(e => { console.error("FAIL:", e.message); process.exit(1); });
NODEEOF
  [ $? -ne 0 ] && FAIL=1
fi

if [ $FAIL -eq 0 ]; then
  echo "verify-make-workflows: PASS"
  exit 0
else
  echo "verify-make-workflows: FAIL"
  exit 1
fi
