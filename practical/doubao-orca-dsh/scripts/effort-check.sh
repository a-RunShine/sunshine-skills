#!/usr/bin/env bash
# List Doubao models whose reasoning-effort metadata Orca has not confirmed yet.
# Read-only. Exit codes: 0 all confirmed/expected, 2 malformed response, 3 unconfirmed models.
set -u

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=_common.sh
. "$HERE/_common.sh"
ORCA=$(resolve_orca)

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 is required for effort-check.sh" >&2
  exit 2
fi

json=$("$ORCA" agent models --agent dsh --json 2>/dev/null)

python3 - "$json" <<'PY'
import json, sys

try:
    d = json.loads(sys.argv[1])
except Exception as e:
    print(f"FAIL  could not parse Orca catalog JSON: {e}")
    sys.exit(2)

models = d.get("result", {}).get("models") if isinstance(d, dict) else None
if not isinstance(models, list):
    print("FAIL  Orca catalog response has no 'result.models' list.")
    sys.exit(2)

doubao = [m for m in models if str(m.get("id", "")).startswith('["doubao"')]
unknown = [m for m in doubao if m.get("effortsKnown") is False]
no_efforts = [
    m for m in doubao
    if not (m.get("efforts") or []) and m.get("effortsKnown") is not False
]

print(f"Doubao models: {len(doubao)}, unconfirmed efforts: {len(unknown)}")

if unknown:
    print("UNCONFIRMED (chat hides the reasoning-effort control):")
    for m in unknown:
        print(f"  - {m.get('label')}  {m.get('id')}")
    print("FIX   Select the model away/back in a chat, open a new chat for it,")
    print("      or launch with --effort low after user confirmation.")
    print("      Details: references/catalog-lifecycle.md")
    sys.exit(3)

if no_efforts:
    print("NOTE  Empty efforts with effortsKnown != false; these likely do not")
    print("      support reasoning (for example 豆包 快速), so no chat control is expected:")
    for m in no_efforts:
        print(f"  - {m.get('label')}  {m.get('id')}")

print("OK    Doubao effort metadata is confirmed (or expected to be empty).")
PY
