#!/usr/bin/env bash
# SessionEnd: persist cancellation in constant work, then prune closed PR state independently.
set -uo pipefail
sid=$(jq -er '.session_id | select(type=="string" and length>0)') || exit 1
bash "$HOME/.claude/hooks/pr-watch.sh" kill-session "$sid" || {
  echo "PR-watch session cancellation failed; inspect pending watchers." >&2
  exit 1
}
setsid nohup bash "$HOME/.claude/hooks/pr-watch.sh" prune >/dev/null 2>&1 < /dev/null &
exit 0
