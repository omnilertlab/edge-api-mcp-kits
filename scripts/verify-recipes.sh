#!/usr/bin/env bash
# verify-recipes.sh — run every recipe in github-monorepo/recipes/ live
# against the Workers and assert the expected verdict + output shape.
# Exit 0 only if every recipe passes with identical Python/Node output.
# Comparison modes (per recipe):
#   exact  — live output must equal the sample file byte-for-byte as JSON
#            (supplier-onboarding: example.com markdown is a fixed 25 words)
#   benchmark — the ranking's stable fields (leader, per-site ai_score,
#            domain_score, signals) must equal the sample file, in rank
#            order; each markdown_words is asserted to be a positive
#            integer in both runs instead (competitor-ai-benchmark: the
#            homepages' lengths drift with every site update, so they are
#            reported, not pinned)
#   prospect — same idea for prospect-domain-audit: the prospects list's
#            stable fields (leader, failed_checks, per-prospect
#            email/domain/ai scores, qualified flags, signals) must equal
#            the sample file, in rank order; each markdown_words is
#            asserted to be a positive integer instead.
#   batch — batch-sanctions-screen: the verdict is FAIL by design (the
#            demo watchlist contains two sanctioned names), so both
#            recipes must exit 1 and the verdict + flagged/cleared +
#            failed_checks + per-name match_count/status/top_match must
#            equal the sample file, in watchlist order.
#   batch-vat — batch-vat-iban-validation: same shape, but the demo
#            list is five supplier payment details (VAT + IBAN each);
#            verdict FAIL by design (two valid, three invalid), so both
#            recipes must exit 1 and the verdict + valid/invalid +
#            failed_checks + per-entry vat/iban fields must equal the
#            sample file, in list order.
# Usage: bash scripts/verify-recipes.sh
#   RECIPES_DIR env override exists so the failure branch is testable
#   without touching the live recipes (copy the dir, break a base URL,
#   point RECIPES_DIR at the copy, expect exit 1).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RECIPES_DIR="${RECIPES_DIR:-$ROOT/github-monorepo/recipes}"
FAIL=0

cd "$RECIPES_DIR" || { echo "recipes dir missing: $RECIPES_DIR"; exit 1; }

# name|mode|sample
RECIPES="supplier-onboarding|exact|sample-output.json
customer-kyc|stable|customer-kyc-sample-output.json
competitor-ai-benchmark|benchmark|competitor-ai-benchmark-sample-output.json
prospect-domain-audit|prospect|prospect-domain-audit-sample-output.json
batch-sanctions-screen|batch|batch-sanctions-screen-sample-output.json
batch-vat-iban-validation|batch-vat|batch-vat-iban-validation-sample-output.json"

for spec in $RECIPES; do
  name="${spec%%|*}"; rest="${spec#*|}"
  mode="${rest%%|*}"; sample="${rest#*|}"
  echo "--- $name.py ---"
  python3 "$name.py" > "/tmp/verify-recipe-$name-py.json" 2>"/tmp/verify-recipe-$name-py.err"
  PY_EXIT=$?
  # batch / batch-vat mode: the demo verdict is FAIL by design, so exit 1
  # is the expected outcome (any other non-zero exit is a real failure).
  if [ "$mode" = "batch" ] || [ "$mode" = "batch-vat" ]; then
    if [ $PY_EXIT -ne 1 ]; then
      echo "FAIL: python recipe exit $PY_EXIT (batch expects 1, verdict FAIL)"; cat "/tmp/verify-recipe-$name-py.err"; FAIL=1; continue
    else
      echo "python: exit 1 (verdict FAIL, as designed)"
    fi
  elif [ $PY_EXIT -ne 0 ]; then
    echo "FAIL: python recipe exit $PY_EXIT"; cat "/tmp/verify-recipe-$name-py.err"; FAIL=1; continue
  else
    echo "python: exit 0"
  fi

  echo "--- $name.mjs ---"
  node "$name.mjs" > "/tmp/verify-recipe-$name-js.json" 2>"/tmp/verify-recipe-$name-js.err"
  JS_EXIT=$?
  if [ "$mode" = "batch" ] || [ "$mode" = "batch-vat" ]; then
    if [ $JS_EXIT -ne 1 ]; then
      echo "FAIL: node recipe exit $JS_EXIT (batch expects 1, verdict FAIL)"; cat "/tmp/verify-recipe-$name-js.err"; FAIL=1; continue
    else
      echo "node: exit 1 (verdict FAIL, as designed)"
    fi
  elif [ $JS_EXIT -ne 0 ]; then
    echo "FAIL: node recipe exit $JS_EXIT"; cat "/tmp/verify-recipe-$name-js.err"; FAIL=1; continue
  else
    echo "node: exit 0"
  fi

  if diff -q "/tmp/verify-recipe-$name-py.json" "/tmp/verify-recipe-$name-js.json" >/dev/null; then
    echo "python/node outputs identical"
  else
    echo "FAIL: python and node outputs differ"; diff "/tmp/verify-recipe-$name-py.json" "/tmp/verify-recipe-$name-js.json"; FAIL=1; continue
  fi

  python3 - "$RECIPES_DIR/$sample" "/tmp/verify-recipe-$name-py.json" "$mode" <<'PYEOF'
import json, sys
sample = json.load(open(sys.argv[1]))
live = json.load(open(sys.argv[2]))
mode = sys.argv[3]
if mode not in ("batch", "batch-vat"):
    assert live["verdict"] == "PASS", f"live verdict {live['verdict']}"
if mode == "batch-vat":
    assert live.get("audit") == sample.get("audit"), f"audit {live.get('audit')!r} != sample {sample.get('audit')!r}"
    assert live.get("verdict") == sample.get("verdict"), f"verdict {live.get('verdict')!r} != sample {sample.get('verdict')!r}"
    assert live.get("valid") == sample.get("valid"), f"valid {live.get('valid')!r} != sample {sample.get('valid')!r}"
    assert live.get("invalid") == sample.get("invalid"), f"invalid {live.get('invalid')!r} != sample {sample.get('invalid')!r}"
    assert live.get("failed_checks") == sample.get("failed_checks"), f"failed_checks {live.get('failed_checks')!r} != sample {sample.get('failed_checks')!r}"
    assert len(live["results"]) == len(sample["results"]), f"results length {len(live['results'])} != {len(sample['results'])}"
    for s_entry, l_entry in zip(sample["results"], live["results"]):
        n = s_entry["name"]
        assert l_entry["name"] == n, f"list order: {l_entry['name']} != {n}"
        for k in ("vat_number", "vat_valid", "vat_company", "iban", "iban_valid", "iban_reason", "status"):
            assert l_entry.get(k) == s_entry.get(k), f"{n} field {k}: live {l_entry.get(k)!r} != sample {s_entry.get(k)!r}"
    print(f"live output matches {sys.argv[1]} exactly (verdict {live['verdict']}, valid {live['valid']}, invalid {live['invalid']})")
elif mode == "batch":
    assert live.get("audit") == sample.get("audit"), f"audit {live.get('audit')!r} != sample {sample.get('audit')!r}"
    assert live.get("verdict") == sample.get("verdict"), f"verdict {live.get('verdict')!r} != sample {sample.get('verdict')!r}"
    assert live.get("flagged") == sample.get("flagged"), f"flagged {live.get('flagged')!r} != sample {sample.get('flagged')!r}"
    assert live.get("cleared") == sample.get("cleared"), f"cleared {live.get('cleared')!r} != sample {sample.get('cleared')!r}"
    assert live.get("failed_checks") == sample.get("failed_checks"), f"failed_checks {live.get('failed_checks')!r} != sample {sample.get('failed_checks')!r}"
    assert len(live["results"]) == len(sample["results"]), f"results length {len(live['results'])} != {len(sample['results'])}"
    for s_entry, l_entry in zip(sample["results"], live["results"]):
        n = s_entry["name"]
        assert l_entry["name"] == n, f"watchlist order: {l_entry['name']} != {n}"
        for k in ("match_count", "status", "top_match"):
            assert l_entry.get(k) == s_entry.get(k), f"{n} field {k}: live {l_entry.get(k)!r} != sample {s_entry.get(k)!r}"
    print(f"live output matches {sys.argv[1]} exactly (verdict {live['verdict']}, flagged {live['flagged']})")
elif mode == "exact":
    assert live == sample, f"live output != {sys.argv[1]}: {live} vs {sample}"
    print(f"live output matches {sys.argv[1]} exactly (verdict PASS)")
elif mode == "benchmark":
    assert live.get("benchmark") == sample.get("benchmark"), f"benchmark {live.get('benchmark')!r} != sample {sample.get('benchmark')!r}"
    assert live.get("leader") == sample.get("leader"), f"leader {live.get('leader')!r} != sample {sample.get('leader')!r}"
    assert len(live["ranking"]) == len(sample["ranking"]), f"ranking length {len(live['ranking'])} != {len(sample['ranking'])}"
    for s_entry, l_entry in zip(sample["ranking"], live["ranking"]):
        d = s_entry["domain"]
        assert l_entry["domain"] == d, f"rank order: {l_entry['domain']} != {d}"
        for k in ("ai_score", "domain_score", "signals"):
            assert l_entry.get(k) == s_entry.get(k), f"{d} field {k}: live {l_entry.get(k)!r} != sample {s_entry.get(k)!r}"
        mw = l_entry.get("markdown_words")
        assert isinstance(mw, int) and mw > 0, f"{d} markdown_words not a positive int: {mw!r}"
    print(f"live output matches {sys.argv[1]} on all stable fields (leader {live['leader']}); markdown_words positive ints (informational)")
elif mode == "prospect":
    assert live.get("audit") == sample.get("audit"), f"audit {live.get('audit')!r} != sample {sample.get('audit')!r}"
    assert live.get("leader") == sample.get("leader"), f"leader {live.get('leader')!r} != sample {sample.get('leader')!r}"
    assert live.get("failed_checks") == sample.get("failed_checks"), f"failed_checks {live.get('failed_checks')!r} != sample {sample.get('failed_checks')!r}"
    assert len(live["prospects"]) == len(sample["prospects"]), f"prospects length {len(live['prospects'])} != {len(sample['prospects'])}"
    for s_entry, l_entry in zip(sample["prospects"], live["prospects"]):
        d = s_entry["domain"]
        assert l_entry["domain"] == d, f"rank order: {l_entry['domain']} != {d}"
        for k in ("email_score", "domain_score", "ai_score", "qualified", "signals"):
            assert l_entry.get(k) == s_entry.get(k), f"{d} field {k}: live {l_entry.get(k)!r} != sample {s_entry.get(k)!r}"
        mw = l_entry.get("markdown_words")
        assert isinstance(mw, int) and mw > 0, f"{d} markdown_words not a positive int: {mw!r}"
    print(f"live output matches {sys.argv[1]} on all stable fields (leader {live['leader']}); markdown_words positive ints (informational)")
else:
    for k, v in sample.items():
        assert live.get(k) == v, f"field {k}: live {live.get(k)!r} != sample {v!r}"
    mw = live.get("markdown_words")
    assert isinstance(mw, int) and mw > 0, f"markdown_words not a positive int: {mw!r}"
    print(f"live output matches {sys.argv[1]} on all stable fields (verdict PASS); markdown_words={mw} (informational)")
PYEOF
  [ $? -ne 0 ] && FAIL=1
done

if [ $FAIL -eq 0 ]; then
  echo "verify-recipes: PASS"
  exit 0
else
  echo "verify-recipes: FAIL"
  exit 1
fi
