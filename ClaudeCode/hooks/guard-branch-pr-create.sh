#!/usr/bin/env bash
# Deny branch and PR creation unless the create-pr skill was loaded in this session's transcript.
input=$(cat)
cmd=$(jq -r '.tool_input.command // ""' <<<"$input")
[[ -n "$cmd" ]] || exit 0

blocked=""
grep -qE '(^|[^[:alnum:]_-])gh[[:space:]]+pr[[:space:]]+create([[:space:]]|$)' <<<"$cmd" && blocked="gh pr create"
grep -qE '(^|[^[:alnum:]_-])git[[:space:]]+(checkout|switch)[^;&|]*[[:space:]](-b|-B|-c|-C|--create|--force-create)([[:space:]]|=|$)' <<<"$cmd" && blocked="branch creation"
grep -qE '(^|[^[:alnum:]_-])git[[:space:]]+branch[[:space:]]+[^-;&|[:space:]]' <<<"$cmd" && blocked="branch creation"
grep -qE '(^|[^[:alnum:]_-])git[[:space:]]+worktree[[:space:]]+add[^;&|]*[[:space:]]-[bB]([[:space:]]|$)' <<<"$cmd" && blocked="branch creation"
grep -qE '(^|[^[:alnum:]_-])gt[[:space:]]+(create|c|submit|s|ss)([[:space:]]|$)' <<<"$cmd" && blocked="Graphite create/submit"
if grep -qE '(^|[^[:alnum:]_-])gh[[:space:]]+api[^;&|]*/pulls([[:space:]"'"'"']|$)' <<<"$cmd" \
  && grep -qE '(-X|--method)[[:space:]]*POST|[[:space:]]-[fF][[:space:]]|--(raw-)?field' <<<"$cmd"; then
  blocked="PR creation through gh api"
fi
[[ -n "$blocked" ]] || exit 0

transcript=$(jq -r '.transcript_path // ""' <<<"$input")
# Only a real skill load counts: a user-side text block that starts with the skill's base-directory line.
skill_root="${CLAUDE_PLUGIN_ROOT:-$HOME/.claude}/skills/create-pr"
marker="Base directory for this skill: $skill_root"
if [[ -f "$transcript" ]] && jq -r --arg m "$marker" '
    select(.type == "user") | .message.content
    | if type == "string" then . else (.[]? | select(.type? == "text") | .text) end
    | select(type == "string" and (startswith($m + "\n") or . == $m))' "$transcript" 2>/dev/null | grep -q .; then
  exit 0
fi

skill=create-pr
[[ -z "${CLAUDE_PLUGIN_ROOT:-}" ]] || skill=harness:create-pr
reason="Blocked: $blocked is only done through the /$skill skill. If the user asked for a PR or a branch, load that skill and follow it; otherwise ask the user."
jq -n --arg r "$reason" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
