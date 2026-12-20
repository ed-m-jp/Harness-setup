#!/usr/bin/env bash
# SessionEnd: invalidate the PR watchers owned by this session cooperatively, then prune old state in the background.
sid=$(jq -r '.session_id // ""')
[[ -n "$sid" ]] && bash "$HOME/.claude/hooks/pr-watch.sh" kill-session "$sid" >/dev/null 2>&1
setsid nohup bash "$HOME/.claude/hooks/pr-watch.sh" prune >/dev/null 2>&1 < /dev/null &
exit 0
