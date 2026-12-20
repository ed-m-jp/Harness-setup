#!/usr/bin/env bash
# One-off offline comparison. Count external commands in 1 vs 6 polls
# (difference / 5 isolates steady-state from hook startup and teardown).
set -euo pipefail
ROOT=$(mktemp -d)
trap 'rm -rf -- "$ROOT"' EXIT
export HOME="$ROOT/home"
mkdir -p "$HOME/.claude/hooks" "$ROOT/bin"
printf '#!/bin/sh\nexit 99\n' >"$ROOT/bin/gh"
chmod 700 "$ROOT/bin/gh"
export PATH="$ROOT/bin:$PATH"
repo="$ROOT/repo"
git init -q -b pr-branch "$repo"
git -C "$repo" -c user.name=test -c user.email=test@example.invalid commit -q --allow-empty -m fixture
git -C "$repo" remote add origin https://github.com/acme/widgets.git
sha=$(git -C "$repo" rev-parse HEAD)
url=https://github.com/acme/widgets/pull/777
jq -n --arg sha "$sha" --arg url "$url" '
  def page($nodes): {nodes:$nodes,pageInfo:{hasNextPage:false,hasPreviousPage:false,endCursor:"last"}};
  {data:{repository:{pullRequest:{
    id:"PR777",url:$url,number:777,state:"OPEN",headRefName:"pr-branch",headRefOid:$sha,
    headRepository:{nameWithOwner:"acme/widgets"},baseRefName:"master",mergeable:"MERGEABLE",reviewDecision:null,
    commits:{nodes:[{commit:{oid:$sha,statusCheckRollup:{id:"ROLLUP",state:"SUCCESS",contexts:page([
      {__typename:"CheckRun",databaseId:1,name:"test",status:"COMPLETED",conclusion:"SUCCESS",checkSuite:{app:{slug:"github-actions"}}}
    ])}}}]},latestReviews:page([]),reviews:page([]),comments:page([]),reviewThreads:page([])
  }}}}' >"$ROOT/snapshot"
printf '%s\n' "$ROOT/snapshot" >"$ROOT/fixtures"
# A deterministic clock and no real sleeps. Instrument only named external
# commands; this counts invocations, not every fork or kernel syscall.
cat >"$ROOT/instrument" <<'EOF'
for name in jq cat grep sort head sed tail sha256sum cut flock mkdir mktemp dirname mv rm touch git timeout basename; do
  eval "$name() { printf '%s\n' '$name' >> \"\$BENCH_LOG\"; command $name \"\$@\"; }"
done
date() {
  local n
  n=$(<"$BENCH_CLOCK")
  printf '%s\n' "$((n+1))" >"$BENCH_CLOCK"
  printf '%s\n' "$n"
}
sleep() { :; }
EOF
# Three revisions: the original master, the passing pre-simplification
# baseline and the current working tree. No real API calls.
git show a017bbf8d5d8a08cb5e1d48372901427bbd3d1e1:ClaudeCode/hooks/pr-watch.sh >"$ROOT/original"
git show f3c4b33133323d28d4ef47c2a5953683c04a431b:ClaudeCode/hooks/pr-watch.sh >"$ROOT/baseline"
cp ClaudeCode/hooks/pr-watch.sh "$ROOT/candidate"
for revision in original baseline candidate; do
  for polls in 1 6; do
    for repetition in 1 2 3; do
      state="$ROOT/$revision-$polls-$repetition"
      mkdir -p "$state"; printf 'me-dev\n' >"$state/me"
      export PR_WATCH_STATE_ROOT="$state" PR_WATCH_FIXTURES="$ROOT/fixtures"
      export PR_WATCH_QUIET="$polls" PR_WATCH_INTERVAL=0 PR_WATCH_SETTLE=0 PR_WATCH_MAX_ARM=100
      input=$(jq -nc --arg cwd "$repo" --arg url "$url" \
        '{tool_input:{command:"gh pr create --draft"},tool_response:{stdout:$url},hook_event_name:"PostToolUse",session_id:"bench",tool_use_id:"tool-bench",cwd:$cwd}')
      if [[ "$revision" != original ]]; then
        printf '{"hook_event_name":"SessionStart","session_id":"bench","source":"startup"}' | bash "$ROOT/$revision"
        jq '.hook_event_name="PreToolUse"' <<<"$input" | bash "$ROOT/$revision"
      fi
      : >"$state/commands"; printf '0\n' >"$state/clock"
      start=$(date +%s%N)
      code=0
      BASH_ENV="$ROOT/instrument" BENCH_LOG="$state/commands" BENCH_CLOCK="$state/clock" \
        bash "$ROOT/$revision" <<<"$input" >"$state/output" 2>&1 || code=$?
      end=$(date +%s%N)
      actual=$(cat "$state/.calls" 2>/dev/null || echo 0)
      if [[ "$code" != 2 || "$actual" != "$polls" ]] || ! grep -q "nothing new" "$state/output"; then
        cat "$state/output" >&2
        echo "Benchmark fixture failed: $revision expected=$polls actual=$actual code=$code" >&2
        exit 1
      fi
      printf 'BENCH %s polls=%s repeat=%s commands=%s jq=%s elapsed_ms=%s\n' "$revision" "$polls" "$repetition" \
        "$(wc -l <"$state/commands")" "$(grep -c '^jq$' "$state/commands")" "$(((end-start)/1000000))"
    done
  done
done
