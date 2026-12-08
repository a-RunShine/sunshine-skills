#!/usr/bin/env bash
# Compare the TUI plugin catalog with Orca's dsh chat catalog.
# Read-only. Requires python3 for JSON parsing.
set -u

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ORCA="${ORCA_CLI_COMMAND:-orca}"
if ! command -v "$ORCA" >/dev/null 2>&1; then
  ORCA="/Applications/Orca.app/Contents/Resources/bin/orca"
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 is required for catalog-diff.sh" >&2
  exit 1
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

tui_models = tui.get("models", []) if isinstance(tui, dict) else []
orca_models = orca.get("result", {}).get("models", []) if isinstance(orca, dict) else []
orca_doubao = [m for m in orca_models if str(m.get("id", "")).startswith('["doubao"')]

print(f"Orca dsh catalog   : {len(orca_models)} models, {len(orca_doubao)} Doubao")

if port == "not-running":
    print("SKIP  dsh-tui is not running; start it to compare the TUI catalog.")
    sys.exit(0)

print(f"TUI plugin catalog : {len(tui_models)} models (port {port})")

if len(orca_doubao) < len(tui_models):
    print("HINT  Orca chat is missing live-menu models.")
    print("      Check the acp process start time against ~/.dsh/doubao-models-http.json fetchedAt.")
    print("      Close all dsh chat tabs, confirm no --profile acp process, then open a new chat.")
else:
    print("OK    Orca chat has at least as many Doubao models as the TUI catalog.")
PY
