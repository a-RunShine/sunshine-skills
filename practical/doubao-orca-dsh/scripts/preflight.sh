#!/usr/bin/env bash
# Read-only preflight for the Doubao + Orca/DSH integration.
# Prints PASS/FAIL lines and exits 1 if any required check fails.
set -u

ORCA="${ORCA_CLI_COMMAND:-orca}"
if ! command -v "$ORCA" >/dev/null 2>&1; then
  ORCA="/Applications/Orca.app/Contents/Resources/bin/orca"
fi

fail=0
pass() { printf 'PASS  %s\n' "$1"; }
warn() { printf 'WARN  %s\n' "$1"; }
bad()  { printf 'FAIL  %s\n' "$1"; fail=1; }

if command -v dsh >/dev/null 2>&1; then
  pass "dsh: $(dsh --version 2>/dev/null | head -1)"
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
  n=$(grep -o '"key"' "$cache" 2>/dev/null | wc -l | tr -d ' ')
  pass "live model cache: $n entries"
else
  warn "live model cache missing: ~/.dsh/doubao-models-http.json"
fi

if [ "$fail" -ne 0 ]; then
  printf '\nPreflight failed. Fix FAIL items before install/upgrade.\n'
  exit 1
fi

printf '\nPreflight passed.\n'
