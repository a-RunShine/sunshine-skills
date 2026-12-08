#!/usr/bin/env bash
# Read-only preflight for the Doubao + Orca/DSH integration.
# Prints PASS/WARN/FAIL lines and exits 1 if any required check fails.
set -u

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=_common.sh
. "$HERE/_common.sh"
ORCA=$(resolve_orca)

fail=0
pass() { printf 'PASS  %s\n' "$1"; }
warn() { printf 'WARN  %s\n' "$1"; }
bad()  { printf 'FAIL  %s\n' "$1"; fail=1; }

if command -v dsh >/dev/null 2>&1; then
  dshv=$(dsh --version 2>/dev/null | head -1 | awk '{print $1}' | sed 's/^v//')
  if [ -n "$dshv" ]; then
    case "$dshv" in
      0.2.*|0.1.7*) pass "dsh: $dshv (within 0.1.7..<0.3.0)" ;;
      *) bad "dsh: $dshv outside supported 0.1.7..<0.3.0" ;;
    esac
  else
    bad "dsh: could not read version"
  fi
else
  bad "dsh not found on PATH"
fi

if command -v dsh-tui >/dev/null 2>&1; then
  pass "dsh-tui: $(dsh-tui --version 2>/dev/null | head -1)"
else
  bad "dsh-tui not found on PATH"
fi

if [ -d "$HOME/.dsh/profiles/dsh-tui" ]; then
  pass "profile exists: ~/.dsh/profiles/dsh-tui"
else
  bad "profile missing: ~/.dsh/profiles/dsh-tui"
fi

if [ -d "$HOME/.dsh/profiles/acp" ]; then
  pass "profile exists: ~/.dsh/profiles/acp"
else
  warn "profile missing: ~/.dsh/profiles/acp (Orca chat needs it)"
fi

if command -v "$ORCA" >/dev/null 2>&1; then
  if "$ORCA" status --json 2>/dev/null | grep -q '"running": true'; then
    pass "Orca runtime is running"
  else
    bad "Orca runtime is not running (or status shape changed)"
  fi
else
  bad "orca CLI not found"
fi

if ls /Applications 2>/dev/null | grep -qiE 'Google Chrome|Microsoft Edge|Chromium'; then
  pass "Chromium browser found"
else
  bad "no Chrome/Edge/Chromium found for QR login"
fi

if command -v "$ORCA" >/dev/null 2>&1; then
  if "$ORCA" agent installed --json 2>/dev/null | grep -q '"id": "dsh"'; then
    pass "Orca agent enabled: dsh"
  else
    bad "Orca does not list dsh (enable DeepSeek Harness in Settings)"
  fi
fi

for profile in dsh-tui acp; do
  pkg="$HOME/.dsh/profiles/$profile/package.json"
  if [ -f "$pkg" ] && grep -q 'dsh-connect-doubao-plus' "$pkg"; then
    pass "plugin present in profile: $profile"
  else
    warn "plugin not installed in profile: $profile"
  fi
done

cache="$HOME/.dsh/doubao-models-http.json"
if [ -f "$cache" ]; then
  if command -v python3 >/dev/null 2>&1; then
    n=$(python3 -c "import json,sys; print(len(json.load(open(sys.argv[1])).get('entries', [])))" "$cache" 2>/dev/null || true)
  else
    n=$(grep -o '"key"' "$cache" 2>/dev/null | wc -l | tr -d ' ')
  fi
  if [ -n "${n:-}" ] && [ "$n" -gt 0 ]; then
    pass "live model cache: $n entries"
  else
    warn "live model cache exists but has 0 entries (run a TUI login/refresh)"
  fi
else
  warn "live model cache missing: ~/.dsh/doubao-models-http.json"
fi

port=$(bash "$HERE/find-plugin-port.sh" 2>/dev/null | head -1 || true)
if [ -n "$port" ]; then
  if curl -s -m 2 "http://127.0.0.1:$port/plugins/dsh-connect-doubao-plus/auth" 2>/dev/null | grep -qE '"signedIn": ?true'; then
    pass "plugin login: signedIn true (port $port)"
  else
    bad "plugin login: signedIn is not true (port $port)"
  fi

  if command -v python3 >/dev/null 2>&1; then
    diff_out=$(bash "$HERE/catalog-diff.sh" 2>&1)
    diff_rc=$?
    case "$diff_rc" in
      0)
        case "$diff_out" in
          *SKIP*) warn "dsh-tui catalog parity skipped" ;;
          *) pass "TUI and Orca Doubao catalog parity" ;;
        esac
        ;;
      3)
        bad "TUI and Orca Doubao catalog mismatch"
        printf '%s\n' "$diff_out" | tail -5
        ;;
      *)
        bad "catalog-diff.sh could not compare catalogs"
        printf '%s\n' "$diff_out" | tail -5
        ;;
    esac
  fi
else
  warn "dsh-tui not running; login/catalog parity checks skipped"
fi

if command -v "$ORCA" >/dev/null 2>&1; then
  effort_out=$(bash "$HERE/effort-check.sh" 2>&1)
  effort_rc=$?
  case "$effort_rc" in
    0) pass "Doubao effort metadata confirmed" ;;
    3)
      warn "some Doubao models have unconfirmed reasoning efforts"
      printf '%s\n' "$effort_out" | head -1
      printf 'Run scripts/effort-check.sh for the model list.\n'
      ;;
    *) warn "effort-check.sh could not read the catalog" ;;
  esac
fi

if [ "$fail" -ne 0 ]; then
  printf '\nPreflight failed. Fix FAIL items before install/upgrade.\n'
  exit 1
fi

printf '\nPreflight passed.\n'
