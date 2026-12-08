#!/usr/bin/env bash
# Shared helpers for the Doubao + Orca/DSH skill scripts.

resolve_orca() {
  local orca="${ORCA_CLI_COMMAND:-orca}"
  if command -v "$orca" >/dev/null 2>&1; then
    printf '%s\n' "$orca"
    return 0
  fi
  printf '%s\n' "/Applications/Orca.app/Contents/Resources/bin/orca"
}
