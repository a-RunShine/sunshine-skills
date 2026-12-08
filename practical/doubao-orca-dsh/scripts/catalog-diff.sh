#!/usr/bin/env bash
# Compare the TUI plugin catalog with Orca's dsh chat catalog.
# Read-only in effect: one catalog-refresh POST (x-dsh-doubao-write: 1) drops the
# plugin's discovery memo; it does not change settings.
# Exit codes: 0 ok/skip, 2 malformed response, 3 catalog mismatch.
set -u

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=_common.sh
. "$HERE/_common.sh"
ORCA=$(resolve_orca)

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 is required for catalog-diff.sh" >&2
  exit 2
fi

port=$(bash "$HERE/find-plugin-port.sh" 2>/dev/null | head -1 || true)
if [ -z "$port" ]; then
  port="not-running"
  tui_json='{"models":[]}'
else
  tui_json=$(curl -s -m 5 -X POST \
    -H 'x-dsh-doubao-write: 1' \
    -H 'accept: application/json' \
    "http://127.0.0.1:$port/plugins/dsh-connect-doubao-plus/catalog" 2>/dev/null)
fi

orca_json=$("$ORCA" agent models --agent dsh --json 2>/dev/null)

python3 - "$tui_json" "$orca_json" "$port" <<'PY'
import json, sys

def load(raw, label):
    try:
        return json.loads(raw)
    except Exception as e:
        print(f"FAIL  could not parse {label} JSON: {e}")
        sys.exit(2)

tui = load(sys.argv[1], "TUI catalog")
orca = load(sys.argv[2], "Orca catalog")
port = sys.argv[3]

if port == "not-running":
    orca_models = orca.get("result", {}).get("models", []) if isinstance(orca, dict) else []
    doubao = [m for m in orca_models if str(m.get("id", "")).startswith('["doubao"')]
    print(f"Orca dsh catalog   : {len(orca_models)} models, {len(doubao)} Doubao")
    print("SKIP  dsh-tui is not running; start it to compare the TUI catalog.")
    sys.exit(0)

tui_models = tui.get("models") if isinstance(tui, dict) else None
if not isinstance(tui_models, list) or not tui_models:
    print("FAIL  TUI catalog response has no non-empty 'models' list.")
    print("      Check the plugin port and the dsh-connect-doubao-plus plugin version.")
    sys.exit(2)

orca_models = orca.get("result", {}).get("models") if isinstance(orca, dict) else None
if not isinstance(orca_models, list):
    print("FAIL  Orca catalog response has no 'result.models' list.")
    print("      The orca CLI output shape may have changed; update catalog-diff.sh.")
    sys.exit(2)

def orca_doubao_key(model):
    raw = model.get("id")
    if not isinstance(raw, str):
        return None
    try:
        parsed = json.loads(raw)
        if isinstance(parsed, list) and len(parsed) >= 2 and parsed[0] == "doubao":
            return str(parsed[1])
    except Exception:
        pass
    return raw if raw.startswith('["doubao"') else None

tui_keys = {str(m.get("id")) for m in tui_models if m.get("id") is not None}
orca_keys = {k for k in (orca_doubao_key(m) for m in orca_models) if k}

missing = sorted(tui_keys - orca_keys)
extra = sorted(orca_keys - tui_keys)

print(f"TUI plugin catalog : {len(tui_keys)} Doubao models (port {port})")
print(f"Orca dsh catalog   : {len(orca_keys)} Doubao models")

if missing:
    print("MISSING from Orca chat:")
    for key in missing:
        print(f"  - {key}")
    print("HINT  Close all dsh chat tabs, confirm no --profile acp process, then open a new chat.")
    print("      If it persists after restart, read references/catalog-lifecycle.md.")
    sys.exit(3)

if extra:
    print("EXTRA in Orca chat (not in TUI catalog):")
    for key in extra:
        print(f"  + {key}")
    print("NOTE  Orca may be newer than the TUI catalog; refresh the TUI picker before restarting chat.")
    sys.exit(0)

print("OK    TUI and Orca chat have the same Doubao model keys.")
PY
