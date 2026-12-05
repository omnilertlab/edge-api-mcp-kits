#!/usr/bin/env bash
# verify-windsurf-rules.sh — pin the monorepo Windsurf-rules check.
# For every github-monorepo/windsurf-rules/*.md (excluding README.md):
#   1. frontmatter present with a non-empty description: and trigger: model_decision
#   2. every Worker base URL named is one of the 3 live *.workers.dev bases
#   3. every /v1/... path named exists in that product's live /openapi.json
#   4. the per-rule gotcha strings are present (field names, thresholds, refs)
#   5. every recipes/*.py filename named exists on disk
# Then one live smoke call per product proves the examples in the rules work.
# Exit 0 only if every rule passes. Free tier, no key.
set -u
REPO_DIR="${REPO_DIR:-$(dirname "$0")/../github-monorepo}"
RULES_DIR="$REPO_DIR/windsurf-rules"
fail=0
pass=0

BASES="https://omnilert-compliance-api.yazduniaca.workers.dev https://omnilert-domain-trust-api.yazduniaca.workers.dev https://omnilert-web-markdown-api.yazduniaca.workers.dev"

mapfile -t FILES < <(find "$RULES_DIR" -maxdepth 1 -name '*.md' ! -name 'README.md' | sort)
if [ "${#FILES[@]}" -eq 0 ]; then echo "verify-windsurf-rules: no .md files under $RULES_DIR"; exit 1; fi

# fetch each product's live /openapi.json once, for the path-exists check
TMPDIR_WORK="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_WORK"' EXIT
for base in $BASES; do
  slug="${base#https://}"; slug="${slug%.yazduniaca.workers.dev}"
  if ! curl -s --max-time 20 "$base/openapi.json" -o "$TMPDIR_WORK/$slug.json"; then
    echo "verify-windsurf-rules: could not fetch $base/openapi.json"; fail=1
  fi
done

for f in "${FILES[@]}"; do
  rel="${f#"$REPO_DIR"/}"
  if ! python3 - "$f" "$REPO_DIR" "$TMPDIR_WORK" <<'PYEOF'; then
import json, os, re, sys
path, repo, specdir = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path).read()
# 1. frontmatter
m = re.match(r'^---\n(.*?)\n---\n', text, re.S)
if not m:
    print(f"{path}: no YAML frontmatter block"); sys.exit(1)
fm = m.group(1)
desc = re.search(r'^description:\s*(.+?)\s*$', fm, re.M)
if not desc or not desc.group(1).strip():
    print(f"{path}: frontmatter lacks a non-empty description:"); sys.exit(1)
if not re.search(r'^trigger:\s*model_decision\s*$', fm, re.M):
    print(f"{path}: frontmatter lacks 'trigger: model_decision'"); sys.exit(1)
if re.search(r'^alwaysApply:', fm, re.M):
    print(f"{path}: Cursor frontmatter 'alwaysApply' leaked into a Windsurf rule"); sys.exit(1)
body = text[m.end():]
# 2. base URLs must be one of the 3 live bases
bases = {
  "https://omnilert-compliance-api.yazduniaca.workers.dev",
  "https://omnilert-domain-trust-api.yazduniaca.workers.dev",
  "https://omnilert-web-markdown-api.yazduniaca.workers.dev",
}
for url in sorted(set(re.findall(r'https://[a-z0-9-]+\.yazduniaca\.workers\.dev', body))):
    if url not in bases:
        print(f"{path}: unknown Worker base URL {url}"); sys.exit(1)
# 3. every /v1/... path named must exist in that product's live /openapi.json
specs = {}
for slug in ("omnilert-compliance-api", "omnilert-domain-trust-api", "omnilert-web-markdown-api"):
    try:
        specs[slug] = set(json.load(open(os.path.join(specdir, slug + ".json")))["paths"].keys())
    except Exception as e:
        print(f"{path}: cannot read live spec for {slug}: {e}"); sys.exit(1)
# (paths are checked against all 3 specs — a rule may name a path without its base on the same line)
for p in sorted(set(re.findall(r'(/v1/[a-z/-]+)', body))):
    if not any(p in s for s in specs.values()):
        print(f"{path}: path {p} not in any live /openapi.json"); sys.exit(1)
# 4. per-rule gotcha strings
need = {
  "omnilert-compliance.md": ["threshold=0.8", "IE6388047V", "DE136695976", "screen_sanctions", "validate_eu_vat", "validate_iban", "0.6"],
  "omnilert-domain-trust.md": ["deliverabilityScore", "verify_email_deliverability", "audit_domain_trust", "test@gmail.com"],
  "omnilert-web-markdown.md": ["llms.txt", "webpage_to_markdown", "audit_ai_readiness", "5 minutes"],
  "omnilert-recipes.md": ["supplier-onboarding.py", "customer-kyc.py", "competitor-ai-benchmark.py", "prospect-domain-audit.py", "batch-sanctions-screen.py", "batch-vat-iban-validation.py", "deliverabilityScore"],
}
for needle in need.get(os.path.basename(path), []):
    if needle not in body:
        print(f"{path}: missing gotcha string {needle!r}"); sys.exit(1)
# 5. every recipes/*.py named must exist on disk
for name in sorted(set(re.findall(r'recipes/([a-z0-9-]+\.py)', body))):
    if not os.path.isfile(os.path.join(repo, "recipes", name)):
        print(f"{path}: recipes/{name} does not exist"); sys.exit(1)
print(f"{path}: OK")
PYEOF
    fail=1
  else
    pass=$((pass + 1))
  fi
done

echo "--- live smoke: one call per product (free tier, no key) ---"
smoke() { # $1 label $2 url $3 grep-pattern
  code=$(curl -s -o /tmp/windsurf-smoke.json -w '%{http_code}' --max-time 20 "$2")
  if [ "$code" = "200" ] && grep -q "$3" /tmp/windsurf-smoke.json; then
    echo "$1: HTTP 200 + $3"; pass=$((pass + 1))
  else
    echo "$1: FAILED (HTTP $code)"; fail=1
  fi
}
smoke "compliance screen" "https://omnilert-compliance-api.yazduniaca.workers.dev/v1/sanctions/screen?name=Vladimir%20Putin" '"matchCount":2'
smoke "domain-trust email" "https://omnilert-domain-trust-api.yazduniaca.workers.dev/v1/email/verify?email=test@gmail.com" '"deliverabilityScore":100'
smoke "web-markdown" "https://omnilert-web-markdown-api.yazduniaca.workers.dev/v1/markdown?url=https://example.com" '"wordCount":25'

echo "---"
if [ "$fail" -eq 0 ]; then
  echo "verify-windsurf-rules: PASS (${#FILES[@]} rules + 3 live smoke calls)"
  exit 0
else
  echo "verify-windsurf-rules: FAIL"
  exit 1
fi
