#!/usr/bin/env bash
# SessionEnd: release matching polling tokens, then prune closed PR state independently.
set -uo pipefail
watcher="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/pr-watch.sh"
sid=$(jq -er '.session_id | select(type=="string" and length>0)') || exit 1
bash "$watcher" kill-session "$sid" || {
  echo "PR-watch session cancellation failed; inspect pending watchers." >&2
  exit 1
}
setsid nohup bash "$watcher" prune >/dev/null 2>&1 < /dev/null &
exit 0
