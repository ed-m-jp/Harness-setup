#!/usr/bin/env bash
# Tests for pr-watch.sh: runs the real hook against fake GitHub replies, in a temp folder. Touches no real PR.
# Run: bash ~/.claude/hooks/pr-watch-test.sh   (about 40 s)
set -uo pipefail
HOOK="$HOME/.claude/hooks/pr-watch.sh"
bash -n "$HOOK" || exit 1
URL="https://github.com/acme/widgets/pull/777"
ROOT=$(mktemp -d)
# Removed on exit, interrupted runs included; kept when a check failed so it can be inspected.
trap '[[ $FAIL == 0 && $ROOT == /tmp/tmp.* ]] && rm -r -- "$ROOT"' EXIT
REPO="$ROOT/repo"; BRANCH="pr-branch"
git init -q -b "$BRANCH" "$REPO" && git -C "$REPO" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init || exit 1
git -C "$REPO" remote add origin https://github.com/acme/widgets.git || exit 1
SHA=$(git -C "$REPO" rev-parse HEAD) || exit 1
PASS=0; FAIL=0

check()  { jq -nc --arg n "$1" --arg s "$2" --arg c "$3" --argjson id "$4" --arg app "${5:-github-actions}" \
  '{__typename: "CheckRun", databaseId: $id, name: $n, status: $s, conclusion: (if $c == "" then null else $c end), detailsUrl: "https://github.com/acme/widgets/runs/\($id)", checkSuite: {app: {slug: $app}}}'; }
status() { jq -nc --arg n "$1" --arg s "$2" '{__typename: "StatusContext", context: $n, state: $s, targetUrl: "https://ci.example/\($n)"}'; }
thread() { jq -nc --arg id "$1" --arg c "$2" --arg who "$3" --arg type "$4" --argjson resolved "${5:-false}" \
  '{id: $id, isResolved: $resolved, path: "app/X.php", line: 3, comments: {nodes: [{id: $c, body: "<b>please</b> rename this", url: "https://x/\($c)", author: {login: $who, __typename: $type}}]}}'; }
approved() { jq -nc --arg who "$1" --arg sha "$SHA" '{state:"APPROVED",commit:{oid:$sha},author:{login:$who,__typename:"User"}}'; }
# A fake GitHub reply. $1 = spec: {state, head, checks, threads, latest}
fx() { jq -n --argjson s "$1" --arg b "$BRANCH" --arg sha "$SHA" --arg url "$URL" '
  def page($nodes): {nodes:$nodes,pageInfo:{hasNextPage:false,hasPreviousPage:false}};
  ($s.sha // $sha) as $h |
  {data:{repository:{pullRequest:{
    url:$url,number:777,state:($s.state // "OPEN"),headRefName:($s.head // $b),
    headRefOid:$h,headRepository:{nameWithOwner:($s.headRepo // "acme/widgets")},
    baseRefName:"master",mergeable:($s.mergeable // "MERGEABLE"),reviewDecision:($s.reviewDecision // null),
    commits:{nodes:[{commit:{oid:$h,statusCheckRollup:(if $s.nullCI then null else
      {state:($s.rollupState // "SUCCESS"),contexts:page($s.checks // [])} end)}}]},
    latestReviews:page($s.latest // []),reviews:page([]),comments:page([]),
    reviewThreads:page([($s.threads // [])[]|.comments=page(.comments.nodes)])
  }}}} |
  if $s.truncated then .data.repository.pullRequest.reviewThreads.pageInfo.hasNextPage=true else . end |
  if $s.error then .errors=[{message:"partial data"}] else . end' ; }

# run_case <name> <round> <seen JSON> <extra VAR=value...> -- <spec...>; sets OUT CODE SECS D CALLS
run_case() {
  local name=$1 round=$2 seen=$3 i=0 t0; shift 3
  local -a extra=(); while [[ "$1" != -- ]]; do extra+=("$1"); shift; done; shift
  CASE="$ROOT/$name"; D="$CASE/state/acme_widgets_777"
  mkdir -p "$D"; echo me-dev > "$CASE/state/me"
  if [[ "$round" != none ]]; then echo "$round" > "$D/round"; echo "$seen" > "$D/seen.json"; fi
  : > "$CASE/fixtures"
  for s in "$@"; do fx "$s" > "$CASE/fx$i.json"; echo "$CASE/fx$i.json" >> "$CASE/fixtures"; i=$((i + 1)); done
  local cmd="${CMD:-bash $HOOK rearm $URL}"
  local input; input=$(jq -nc --arg cmd "$cmd" --arg cwd "$REPO" --arg resp "${RESP:-}" \
    '{tool_input: {command: $cmd}, tool_response: {stdout: $resp}, hook_event_name: "PostToolUse", session_id: "test", cwd: $cwd}')
  t0=$(date +%s)
  OUT=$(
    export PR_WATCH_STATE_ROOT="$CASE/state" PR_WATCH_FIXTURES="$CASE/fixtures" PR_WATCH_INTERVAL=1 PR_WATCH_SETTLE=0 \
      PR_WATCH_QUIET=4 PR_WATCH_MAX_CI_WAIT=3 PR_WATCH_MAX_ARM=30
    for kv in "${extra[@]}"; do export "$kv"; done
    bash "$HOOK" <<<"$input" 2>&1
  ); CODE=$?
  SECS=$(( $(date +%s) - t0 )); CALLS=$(cat "$CASE/state/.calls" 2>/dev/null || echo 0)
  CUR="$name"
}
ok()   { PASS=$((PASS + 1)); echo "PASS  $CUR: $1"; }
bad()  { FAIL=$((FAIL + 1)); echo "FAIL  $CUR: $1"; echo "      exit=$CODE secs=$SECS calls=$CALLS round=$(cat "$D/round" 2>/dev/null) seen=$(tr -d ' \n' < "$D/seen.json" 2>/dev/null)"; echo "$OUT" | sed 's/^/      | /' | head -20; }
expect() { local desc=$1; shift; if "$@"; then ok "$desc"; else bad "$desc"; fi; }
has()    { grep -qF -- "$1" <<<"$OUT"; }
lacks()  { ! grep -qF -- "$1" <<<"$OUT"; }
round_is() { [[ "$(jq -r '.round' "$D/state.json" 2>/dev/null)" == "$1" ]]; }
seen_has() { jq -e --arg id "$1" '.seen|index($id) != null' "$D/state.json" >/dev/null 2>&1; }
pending_has() { jq -e --arg id "$1" '[.pending.items[].id]|index($id) != null' "$D/state.json" >/dev/null 2>&1; }
state_cmd() { PR_WATCH_STATE_ROOT="$CASE/state" bash "$HOOK" "$@"; }
ack_round() { state_cmd ack "$URL" "$1" >/dev/null; }

PASSING=$(check PHPStan COMPLETED SUCCESS 1)
FAILING=$(check PHPCS COMPLETED FAILURE 61)
RUNNING=$(check tests-pest IN_PROGRESS "" 70)
HUMAN=$(thread T1 C1 reviewer-bob User)
BOT=$(thread T2 C2 coderabbitai Bot)
RESOLVED=$(thread T3 C3 reviewer-carol User true)
MINE=$(thread T4 C4 me-dev User)

run_case merged 0 '[]' -- '{"state": "MERGED"}'
expect "exits quietly" test "$CODE" = 0 -a -z "$OUT"
expect "state folder removed" test ! -d "$D"

run_case approved-green 0 '[]' -- "{\"latest\": [$(approved a), $(approved b)], \"checks\": [$PASSING]}"
expect "wakes with approvals + green CI" test "$CODE" = 2
expect "message says approvals and green CI" has "2 current-head approvals and green CI"
expect "marked stopped" jq -e '.stopped' "$D/state.json"

run_case approved-green-new-comment 0 '[]' -- "{\"latest\": [$(approved a), $(approved b)], \"checks\": [$PASSING], \"threads\": [$BOT]}"
expect "does not stop on approvals while a comment is unseen" lacks "green CI"
expect "delivers the comment" has "[thread, bot]"
expect "round counted" round_is 1

run_case approved-red-seen 1 '["check:61"]' -- "{\"latest\": [$(approved a), $(approved b)], \"checks\": [$FAILING]}"
expect "does not stop on approvals while CI is red" lacks "green CI"
expect "ends on the quiet timer" has "nothing new"
expect "round unchanged" round_is 1

run_case fail-waits-for-ci 0 '[]' -- "{\"checks\": [$FAILING, $RUNNING]}"
expect "waits for running CI, then sends at the 3 s cap" test "$SECS" -ge 3
expect "one failing check delivered" has "0 new comment(s), 1 failing check(s)"
expect "check line shown" has "[check] PHPCS: FAILURE"
expect "round 1" round_is 1
expect "check retained pending" pending_has "check:61"
expect "not seen before acknowledgement" bash -c 'jq -e ".seen|length==0" "$0" >/dev/null' "$D/state.json"
expect "ack succeeds" ack_round 1
expect "check marked seen after ack" seen_has "check:61"

run_case fail-then-ci-done 0 '[]' PR_WATCH_MAX_CI_WAIT=100 -- "{\"checks\": [$FAILING, $RUNNING]}" "{\"checks\": [$FAILING, $RUNNING]}" "{\"checks\": [$FAILING, $(check tests-pest COMPLETED FAILURE 62)]}"
expect "sends once CI finished, both failures in one round" has "2 failing check(s)"
expect "polled until CI finished" test "$CALLS" -ge 3

run_case comment-goes-now 0 '[]' -- "{\"checks\": [$RUNNING], \"threads\": [$HUMAN, $BOT, $RESOLVED, $MINE]}"
expect "comments go out without waiting for CI" test "$CALLS" = 2
expect "human + bot comment, not resolved or own" has "2 new comment(s), 0 failing check(s)"
expect "human marked HUMAN" has "[thread, HUMAN] reviewer-bob"
expect "bot marked bot" has "[thread, bot] coderabbitai"
expect "HTML stripped from summary" lacks "<b>"
expect "resolved thread skipped" lacks "reviewer-carol"
expect "own comment skipped" bash -c '[[ $(cat "$0") != *C4* ]]' "$D/state.json"
expect "human instructions included" has "HUMAN threads and comments: never reply"
expect "round summary requested" has "End the round with a short summary"
expect "CodeRabbit push-back covered" has "Not worth fixing: reply on the thread with the reason and resolve it"

run_case branch-mismatch 0 '[]' -- "{\"head\": \"someone-elses-branch\", \"threads\": [$HUMAN]}"
expect "tells the agent not to fix" has "isn't checked out"
expect "round not used" round_is 0
expect "comment not marked seen" jq -e '.seen==[] and .pending==null' "$D/state.json"

run_case conflict 0 '[]' -- '{"mergeable": "CONFLICTING"}'
expect "conflict wakes the agent" has "1 merge conflict(s)"
expect "conflict line names the base" has "[conflict] the PR branch conflicts with master"
expect "merge instructions included" has "never rebase"

run_case conflict-seen 1 "[\"conflict:$SHA\"]" -- '{"mergeable": "CONFLICTING"}'
expect "same conflict not sent twice" has "nothing new"

run_case approved-green-conflicting 0 "[\"conflict:$SHA\"]" -- "{\"mergeable\": \"CONFLICTING\", \"latest\": [$(approved a), $(approved b)], \"checks\": [$PASSING]}"
expect "does not stop on approvals while conflicting" lacks "green CI"

run_case mergeable-unknown 0 '[]' -- '{"mergeable": "UNKNOWN"}'
expect "UNKNOWN (GitHub still computing) is not a conflict" lacks "[conflict]"

run_case coderabbit-and-status 0 '[]' -- "{\"checks\": [$(check CodeRabbit COMPLETED FAILURE 80 coderabbitai), $(status ci/legacy ERROR)]}"
expect "CodeRabbit's check ignored" lacks "[check] CodeRabbit"
expect "status-style check delivered" has "[check] ci/legacy: ERROR"

run_case flaky-rerun 1 '["check:61"]' -- "{\"checks\": [$(check PHPCS COMPLETED FAILURE 63)]}"
expect "a re-run that fails again is new" has "1 failing check(s)"

run_case already-seen 1 '["C1"]' -- "{\"threads\": [$HUMAN]}"
expect "seen comment not sent again" has "nothing new"

run_case last-round 5 '[]' -- "{\"threads\": [$HUMAN]}"
expect "round 6 says it's the last" has "This is the last round"

run_case round-cap 6 '[]' -- "{\"threads\": [$HUMAN]}"
expect "no watch after 6 rounds" test "$CODE" = 0 -a -z "$OUT" -a "$CALLS" = 0

run_case quiet 0 '[]' -- "{\"checks\": [$PASSING]}"
expect "quiet stop after the quiet period" has "nothing new"
expect "quiet stop not before 4 s" test "$SECS" -ge 4

run_case ci-holds-quiet 0 '[]' PR_WATCH_MAX_ARM=8 -- "{\"checks\": [$RUNNING]}"
expect "running CI holds the quiet timer until the max watch time" test "$SECS" -ge 8

CMD="ls -la" run_case unrelated-command 0 '[]' -- '{}'
expect "other Bash commands do nothing" test "$CODE" = 0 -a -z "$OUT" -a "$CALLS" = 0

CMD="gh pr create --draft --title x --body-file y" RESP="$URL" run_case pr-create none '[]' -- "{\"threads\": [$HUMAN]}"
expect "gh pr create starts a fresh watch" has "round 1/6"
expect "stores the PR URL" jq -e --arg url "$URL" '.url==$url' "$D/state.json"


run_case stale-approval 0 '[]' PR_WATCH_QUIET=1 -- "{\"latest\": [$(approved a | jq '.commit.oid="bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"'), $(approved b)], \"checks\": [$PASSING]}"
expect "stale approval does not count" lacks "approvals and green CI"

run_case empty-ci 0 '[]' PR_WATCH_QUIET=1 -- "{\"latest\": [$(approved a), $(approved b)], \"checks\": []}"
expect "empty CI never green" lacks "approvals and green CI"
expect "reports unconfirmed CI" has "CI is not confirmed green"

run_case null-ci 0 '[]' PR_WATCH_QUIET=1 -- "{\"latest\": [$(approved a), $(approved b)], \"nullCI\": true}"
expect "null rollup never green" lacks "approvals and green CI"

run_case cancelled-ci 0 '[]' PR_WATCH_QUIET=1 -- "{\"latest\": [$(approved a), $(approved b)], \"checks\": [$(check build COMPLETED CANCELLED 75)]}"
expect "cancelled CI never green" lacks "approvals and green CI"

run_case unknown-mergeability 0 '[]' PR_WATCH_QUIET=1 -- "{\"latest\": [$(approved a), $(approved b)], \"mergeable\":\"UNKNOWN\", \"checks\": [$PASSING]}"
expect "unknown mergeability never ready" lacks "approvals and green CI"

run_case partial-query 0 '[]' PR_WATCH_QUIET=1 -- '{"error":true}'
expect "partial GraphQL data reported incomplete" has "monitoring incomplete"
expect "partial result retains state" test -f "$D/state.json"

run_case truncated-query 0 '[]' PR_WATCH_QUIET=1 -- '{"truncated":true}'
expect "truncated pages reported incomplete" has "monitoring incomplete"
expect "truncated result not acknowledged" jq -e '.seen==[] and .pending==null' "$D/state.json"

run_case wrong-sha 0 '[]' -- "{\"sha\":\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\", \"threads\":[$HUMAN]}"
expect "different local head refuses remediation" has "local HEAD differs"
expect "wrong head consumes no round" round_is 0

run_case wrong-repo 0 '[]' -- "{\"headRepo\":\"other/widgets\", \"threads\":[$HUMAN]}"
expect "same branch in wrong repository refused" has "push repository differs"
expect "wrong repository consumes no round" round_is 0

run_case settled-disappeared 0 '[]' PR_WATCH_QUIET=1 -- "{\"threads\":[$HUMAN]}" '{}'
expect "disappeared feedback does not deliver empty round" round_is 0
expect "disappeared feedback not acknowledged" jq -e '.pending==null and .seen==[]' "$D/state.json"

run_case settled-closed 0 '[]' -- "{\"threads\":[$HUMAN]}" '{"state":"MERGED"}'
expect "closed during settle not delivered" test "$CODE" = 0
expect "closed state removed" test ! -d "$D"

run_case recovery 0 '[]' -- "{\"threads\":[$HUMAN]}"
expect "round persisted for recovery" pending_has C1
input=$(jq -nc --arg cmd "gh pr create --draft" --arg cwd "$REPO" --arg url "$URL" '{tool_input:{command:$cmd},tool_response:{stdout:$url},hook_event_name:"PostToolUse",session_id:"duplicate",cwd:$cwd}')
OUT=$(PR_WATCH_STATE_ROOT="$CASE/state" PR_WATCH_FIXTURES="$CASE/fixtures" PR_WATCH_INTERVAL=1 PR_WATCH_SETTLE=0 PR_WATCH_QUIET=1 bash "$HOOK" <<<"$input" 2>&1); CODE=$?
expect "automatic arm does not replay pending feedback" test "$CODE" = 0 -a -z "$OUT"
expect "automatic arm preserves round" round_is 1
expect "stop retains pending round" state_cmd stop "$URL"
expect "stopped round is recoverable" pending_has C1
expect "explicit rearm clears stopped marker" state_cmd rearm "$URL"
expect "wrong acknowledgement rejected" bash -c 'PR_WATCH_STATE_ROOT="$1" bash "$2" ack "$3" 2 >/dev/null 2>&1; [[ $? != 0 ]]' _ "$CASE/state" "$HOOK" "$URL"
input=$(jq -nc --arg cmd "bash $HOOK rearm $URL" --arg cwd "$REPO" '{tool_input:{command:$cmd},hook_event_name:"PostToolUse",session_id:"recovery",cwd:$cwd}')
OUT=$(PR_WATCH_STATE_ROOT="$CASE/state" PR_WATCH_FIXTURES="$CASE/fixtures" PR_WATCH_INTERVAL=1 PR_WATCH_SETTLE=0 PR_WATCH_QUIET=1 bash "$HOOK" <<<"$input" 2>&1); CODE=$?
expect "explicit rearm replays same round" has "round 1/6"
expect "replay consumes no additional round" round_is 1
expect "acknowledge recovered round" ack_round 1
expect "recovered event now acknowledged" seen_has C1
expect "pending cleared only on ack" jq -e '.pending==null' "$D/state.json"


# Acknowledgement re-arms against current feedback, never repeats acknowledged IDs.
SECOND=$(thread T5 C5 reviewer-new User)
fx "{\"threads\":[$HUMAN,$SECOND]}" >"$CASE/fx0.json"
input=$(jq -nc --arg cmd "bash $HOOK ack $URL 1" --arg cwd "$REPO" '{tool_input:{command:$cmd},hook_event_name:"PostToolUse",session_id:"recovery",cwd:$cwd}')
OUT=$(PR_WATCH_STATE_ROOT="$CASE/state" PR_WATCH_FIXTURES="$CASE/fixtures" PR_WATCH_INTERVAL=1 PR_WATCH_SETTLE=0 PR_WATCH_QUIET=1 bash "$HOOK" <<<"$input" 2>&1); CODE=$?
expect "ack hook re-arms for new feedback" has "round 2/6"
expect "next round contains new item" pending_has C5
expect "previously acknowledged item not repeated" jq -e '[.pending.items[].id]==["C5"]' "$D/state.json"
expect "next round can be acknowledged" ack_round 2

run_case aggregate-pending 0 '[]' PR_WATCH_QUIET=1 -- "{\"latest\":[$(approved a),$(approved b)],\"checks\":[$PASSING],\"rollupState\":\"PENDING\"}"
expect "pending aggregate cannot be reported green" lacks "approvals and green CI"
expect "reports aggregate uncertainty" has "CI is not confirmed green"

run_case changes-requested 0 '[]' PR_WATCH_QUIET=1 -- "{\"latest\":[$(approved a),$(approved b),$(approved c | jq '.state="CHANGES_REQUESTED"')],\"checks\":[$PASSING]}"
expect "latest human change request prevents readiness" lacks "approvals and green CI"

# Two real hook processes against the same temporary PR state. No real GitHub.
CMD="ls -la" run_case overlapping 0 '[]' -- '{}'
input_a=$(jq -nc --arg cwd "$REPO" --arg url "$URL" '{tool_input:{command:"gh pr create --draft"},tool_response:{stdout:$url},hook_event_name:"PostToolUse",session_id:"owner",cwd:$cwd}')
input_b=$(jq -nc --arg cwd "$REPO" --arg url "$URL" '{tool_input:{command:"gh pr create --draft"},tool_response:{stdout:$url},hook_event_name:"PostToolUse",session_id:"other",cwd:$cwd}')
PR_WATCH_STATE_ROOT="$CASE/state" PR_WATCH_FIXTURES="$CASE/fixtures" PR_WATCH_INTERVAL=1 PR_WATCH_SETTLE=0 PR_WATCH_QUIET=30 PR_WATCH_MAX_ARM=40 bash "$HOOK" <<<"$input_a" >"$CASE/owner.log" 2>&1 &
owner_pid=$!
token=""
for (( attempt=0; attempt<100; attempt++ )); do
  token=$(jq -r '.watch.token // ""' "$D/state.json" 2>/dev/null || true)
  [[ -n "$token" ]] && break
  sleep 0.05
done
expect "owner acquired watch identity" test -n "$token"
OUT=$(PR_WATCH_STATE_ROOT="$CASE/state" PR_WATCH_FIXTURES="$CASE/fixtures" PR_WATCH_INTERVAL=1 PR_WATCH_SETTLE=0 PR_WATCH_QUIET=1 bash "$HOOK" <<<"$input_b" 2>&1); CODE=$?
expect "second automatic arm exits quietly" test "$CODE" = 0 -a -z "$OUT"
expect "second arm cannot replace owner" jq -e --arg token "$token" '.watch.token==$token and .session=="owner"' "$D/state.json"
expect "unrelated session end succeeds" state_cmd kill-session other
expect "unrelated session cannot cancel owner" jq -e --arg token "$token" '.watch.token==$token' "$D/state.json"
expect "own session end succeeds" state_cmd kill-session owner
wait "$owner_pid"; CODE=$?
expect "cancelled owner exits without wake" test "$CODE" = 0
expect "session end clears only ownership" jq -e '.watch==null and .round==0 and .pending==null' "$D/state.json"

# A stale process identity must not prevent recovery or signal that PID.
state_cmd start "$URL" >/dev/null
jq --arg pid "$" --arg boot "$(cat /proc/sys/kernel/random/boot_id)" '.watch={pid:$pid,start:"0",boot:$boot,token:"stale"}' "$D/state.json" >"$CASE/stale.json" && mv "$CASE/stale.json" "$D/state.json"
OUT=$(PR_WATCH_STATE_ROOT="$CASE/state" PR_WATCH_FIXTURES="$CASE/fixtures" PR_WATCH_INTERVAL=1 PR_WATCH_SETTLE=0 PR_WATCH_QUIET=1 bash "$HOOK" <<<"$input_b" 2>&1); CODE=$?
expect "stale PID identity permits recovery" has "nothing new"
expect "stale watch is cleared safely" jq -e '.watch==null' "$D/state.json"

echo
if (( FAIL == 0 )); then echo "$PASS passed, 0 failed"; else echo "$PASS passed, $FAIL failed  (temp files kept: $ROOT)"; fi
(( FAIL == 0 ))
