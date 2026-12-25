#!/usr/bin/env bash
# SessionEnd: release matching polling tokens, then prune closed PR state independently.
set -uo pipefail
watcher="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/pr-watch.sh"
sid=$(jq -er '.session_id | select(type=="string" and length>0)') || exit 1
bash "$watcher" kill-session "$sid" || {
  echo "PR-watch session cancellation failed; inspect pending watchers." >&2
  exit 1
}
# Launch an independent session without a platform-specific setsid executable.
# Return a failure if the child cannot be launched; do not wait for pruning.
python3 -c 'import subprocess, sys; subprocess.Popen(sys.argv[1:], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)' \
  bash "$watcher" prune
