#!/usr/bin/env bash
# Find the dsh-tui plugin host webserver port.
# Read-only: reads process list, listens, and probes the auth route.
set -u

pids=$(ps -axo pid,command | grep 'dsh-adapter/host-entry.js' | grep -v grep | awk '{print $1}')

if [ -z "$pids" ]; then
  echo "No dsh-tui host-entry process found. Start dsh-tui first." >&2
  exit 1
fi

found=0
for pid in $pids; do
  ports=$(lsof -nP -iTCP -sTCP:LISTEN -a -p "$pid" 2>/dev/null \
    | awk 'NR>1 {print $9}' | sed 's/.*://' | sort -u)
  for port in $ports; do
    body=$(curl -s -m 1 "http://127.0.0.1:$port/plugins/dsh-connect-doubao-plus/auth" 2>/dev/null)
    case "$body" in
      *'"signedIn"'*)
        printf '%s\n' "$port"
        found=1
        ;;
    esac
  done
done

if [ "$found" -eq 0 ]; then
  echo "Plugin auth route not found on any dsh-tui host port." >&2
  echo "Check that the plugin is installed in the dsh-tui profile and the TUI was restarted." >&2
  exit 1
fi
