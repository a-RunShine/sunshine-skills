#!/usr/bin/env bash
# Start a supervised DSH worker through Orca orchestration.
# Chat workers auto-submit the spec; terminal (TUI) workers get a follow-up
# "start" message because their initial spec may sit unsubmitted.
set -u

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=_common.sh
. "$HERE/_common.sh"
ORCA=$(resolve_orca)

spec=""
title="DSH worker"
model=""
effort=""
worktree="current"
dry_run=0

usage() {
  cat <<'EOF'
Usage: start-dsh-worker.sh --spec <text> [--task-title <text>]
       [--model <id>] [--effort <level>] [--worktree <selector>] [--dry-run]

Starts an Orca orchestration worker with --agent dsh.
If the receipt is a terminal (TUI) worker, sends a "start" message to submit
the initial spec. Chat (structured) workers are left to auto-submit.
EOF
}

wait_for_tui_ready() {
  local dispatch="$1" attempts=30 i=1 out
  while [ "$i" -le "$attempts" ]; do
    out=$("$ORCA" orchestration worker-read --dispatch "$dispatch" --source terminal --limit 60 --json 2>/dev/null || true)
    if printf '%s' "$out" | grep -q 'DSH 还在启动'; then
      sleep 1
      i=$((i+1))
      continue
    fi
    if printf '%s' "$out" | grep -qE '说点什么|dsh-core'; then
      return 0
    fi
    sleep 1
    i=$((i+1))
  done
  return 1
}

while [ $# -gt 0 ]; do
  case "$1" in
    --spec) spec="${2:-}"; shift 2 ;;
    --task-title) title="${2:-}"; shift 2 ;;
    --model) model="${2:-}"; shift 2 ;;
    --effort) effort="${2:-}"; shift 2 ;;
    --worktree) worktree="${2:-}"; shift 2 ;;
    --dry-run) dry_run=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [ -z "$spec" ]; then
  echo "Missing --spec" >&2
  usage >&2
  exit 2
fi
if [ -n "$effort" ] && [ -z "$model" ]; then
  echo "--effort requires --model" >&2
  exit 2
fi

cmd=( "$ORCA" orchestration worker-start
  --environment local
  --worktree "$worktree"
  --agent dsh
  --task-title "$title"
  --spec "$spec"
  --json )
[ -n "$model" ] && cmd+=( --model "$model" )
[ -n "$effort" ] && cmd+=( --effort "$effort" )

if [ "$dry_run" -eq 1 ]; then
  printf 'command:\n'
  for arg in "${cmd[@]}"; do
    printf '  %s\n' "$arg"
  done
  exit 0
fi

out=$("${cmd[@]}" 2>&1)
rc=$?
if [ "$rc" -ne 0 ]; then
  printf '%s\n' "$out"
  exit "$rc"
fi

dispatch=$(printf '%s' "$out" | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"]["dispatchId"])' 2>/dev/null || true)
task=$(printf '%s' "$out" | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"].get("taskId",""))' 2>/dev/null || true)
mode=$(printf '%s' "$out" | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"].get("mode",""))' 2>/dev/null || true)
terminal=$(printf '%s' "$out" | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"].get("terminal",""))' 2>/dev/null || true)

if [ -z "$dispatch" ]; then
  printf '%s\n' "$out"
  echo "Could not parse dispatchId from worker-start output." >&2
  exit 1
fi

printf 'dispatch: %s\ntask: %s\nmode: %s\n' "$dispatch" "$task" "$mode"

if [ "$mode" = "terminal" ]; then
  printf 'terminal worker: waiting for TUI readiness...\n'
  if wait_for_tui_ready "$dispatch"; then
    printf 'TUI ready; sending start trigger...\n'
  else
    printf 'TUI readiness not confirmed; sending start trigger anyway.\n'
  fi
  "$ORCA" orchestration send --to "dispatch:$dispatch" \
    --subject "start" \
    --body "开始执行上面的任务。" \
    --json
  sleep 4
  activity=$("$ORCA" orchestration worker-show --dispatch "$dispatch" --json 2>/dev/null \
    | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"].get("activity",""))' 2>/dev/null || true)
  if [ "$activity" != "working" ]; then
    printf 'worker still idle; pressing Enter in its terminal...\n'
    if [ -n "$terminal" ]; then
      "$ORCA" terminal send --terminal "$terminal" --enter --json >/dev/null 2>&1 || true
    fi
  fi
else
  printf 'structured worker: spec auto-submitted; no send needed.\n'
fi
