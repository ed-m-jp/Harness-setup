#!/usr/bin/env bash
# Request configured reviewers for new pull requests in the configured GitHub organization.
owner=${PR_DEFAULT_REVIEWERS_OWNER:-}
reviewers=${PR_DEFAULT_REVIEWERS:-}
[[ "$owner" =~ ^[A-Za-z0-9-]+$ && -n "$reviewers" ]] || exit 0
input=$(cat)
cmd=$(jq -r '.tool_input.command // ""' <<<"$input")
[[ "$cmd" == *"gh pr create"* ]] || exit 0
url=$(jq -r 'del(.tool_input) | tostring' <<<"$input" | grep -oE "https://github\.com/$owner/[A-Za-z0-9._-]+/pull/[0-9]+" | head -1)
[[ -n "$url" ]] || exit 0
if gh pr edit "$url" --add-reviewer "$reviewers" >/dev/null 2>&1; then
  msg="Requested review from $reviewers on $url"
else
  msg="Could not request review from $reviewers on $url: add them by hand"
fi
event=$(jq -r '.hook_event_name // "PostToolUse"' <<<"$input")
jq -n --arg m "$msg" --arg e "$event" '{systemMessage: $m, hookSpecificOutput: {hookEventName: $e, additionalContext: $m}}'
