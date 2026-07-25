#!/usr/bin/env sh
set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
TMP_ROOT=$(mktemp -d)
trap 'rm -rf "$TMP_ROOT"' EXIT HUP INT TERM

python3 - "$ROOT_DIR/evals/routing.json" "$TMP_ROOT/passing.json" <<'PY'
import json
import sys

source, destination = sys.argv[1:]
cases = json.load(open(source, encoding="utf-8"))["cases"]
results = []
for case in cases:
    triggered = case.get("should_trigger", True)
    results.append({
        "id": case["id"],
        "triggered": triggered,
        "bottleneck": "routing evaluation case",
        "selected_mode": case.get("expected_mode", "none"),
        "first_move": "Execute the first required routing action",
        "acceptance_criteria": "The routing decision matches the fixture",
        "active_modes": [case["expected_mode"]] if triggered else [],
        "loaded_guidance": case.get("required_guidance", []),
        "expected_transition": case.get("expected_transition"),
    })
json.dump({"results": results}, open(destination, "w", encoding="utf-8"))
PY

python3 "$ROOT_DIR/scripts/evaluate.py" --results "$TMP_ROOT/passing.json" >/dev/null

python3 - "$TMP_ROOT/passing.json" "$TMP_ROOT/legacy.json" <<'PY'
import json
import sys

source, destination = sys.argv[1:]
payload = json.load(open(source, encoding="utf-8"))
for result in payload["results"]:
    result["mode"] = result.pop("selected_mode")
    result["guidance"] = result.pop("loaded_guidance")
    result["transition"] = result.pop("expected_transition")
json.dump(payload, open(destination, "w", encoding="utf-8"))
PY

python3 "$ROOT_DIR/scripts/evaluate.py" --results "$TMP_ROOT/legacy.json" >/dev/null

python3 - "$TMP_ROOT/passing.json" "$TMP_ROOT/failing.json" <<'PY'
import json
import sys

source, destination = sys.argv[1:]
payload = json.load(open(source, encoding="utf-8"))
payload["results"][0]["selected_mode"] = "rauch_mode"
json.dump(payload, open(destination, "w", encoding="utf-8"))
PY

if python3 "$ROOT_DIR/scripts/evaluate.py" --results "$TMP_ROOT/failing.json" >/dev/null 2>&1; then
  echo "invalid routing result unexpectedly passed" >&2
  exit 1
fi

echo "eval grader tests passed"
