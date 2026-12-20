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
  def page($nodes): {nodes:$nodes,pageInfo:{hasNextPage:false,hasPreviousPage:false,endCursor:"last"}};
  ($s.sha // $sha) as $h |
  {data:{repository:{pullRequest:{
    id:"PR777",url:$url,number:777,state:($s.state // "OPEN"),headRefName:($s.head // $b),
    headRefOid:$h,headRepository:{nameWithOwner:($s.headRepo // "acme/widgets")},
    baseRefName:"master",mergeable:($s.mergeable // "MERGEABLE"),reviewDecision:($s.reviewDecision // null),
    commits:{nodes:[{commit:{oid:$h,statusCheckRollup:(if $s.nullCI then null else
      {id:"ROLLUP",state:($s.rollupState // "SUCCESS"),contexts:page($s.checks // [])} end)}}]},
    latestReviews:page($s.latest // []),reviews:page([]),comments:page([]),
    reviewThreads:page([($s.threads // [])[]|.comments=page(.comments.nodes)])
  }}}} |
  if $s.truncated then .data.repository.pullRequest.reviewThreads.pageInfo.hasNextPage=true else . end |
  if $s.overflow then .data.repository.pullRequest[$s.overflow].pageInfo |= (.hasNextPage=true|.endCursor="cursor1") else . end |
  if $s.overflowThread then .data.repository.pullRequest.reviewThreads.nodes[0].comments.pageInfo |= (.hasNextPage=true|.endCursor="cursor1") else . end |
  if $s.overflowCI then .data.repository.pullRequest.commits.nodes[0].commit.statusCheckRollup.contexts.pageInfo |= (.hasNextPage=true|.endCursor="cursor1") else . end |
  if $s.error then .errors=[{message:"partial data"}] else . end' ; }


start_session() {
  jq -nc --arg sid "$1" --arg source "${2:-startup}" '{session_id:$sid,hook_event_name:"SessionStart",source:$source}' |
    PR_WATCH_STATE_ROOT="$CASE/state" bash "$HOOK"
}
prepare_event() {
  local payload=$1 sid id
  sid=$(jq -r '.session_id' <<<"$payload")
  if [[ ! -f "$CASE/state/.sessions/$(printf '%s' "$sid" | sha256sum | cut -d ' ' -f1)/generation" ]]; then
    start_session "$sid" || return 1
  fi
  id=$(cat /proc/sys/kernel/random/uuid) || return 1
  payload=$(jq --arg id "$id" '.tool_use_id=$id' <<<"$payload") || return 1
  jq '.hook_event_name="PreToolUse"' <<<"$payload" | PR_WATCH_STATE_ROOT="$CASE/state" bash "$HOOK" || return 1
  printf '%s\n' "$payload"
}

# run_case <name> <round> <seen JSON> <extra VAR=value...> -- <spec...>; sets OUT CODE SECS D CALLS
run_case() {
  local name=$1 round=$2 seen=$3 i=0 t0; shift 3
  local -a extra=(); while [[ "$1" != -- ]]; do extra+=("$1"); shift; done; shift
  CASE="$ROOT/$name"; D="$CASE/state/acme_widgets_777"
  mkdir -p "$D"; echo me-dev > "$CASE/state/me"
  if [[ "$round" != none ]]; then echo "$round" > "$D/round"; echo "$seen" > "$D/seen.json"; fi
  : > "$CASE/fixtures"
  for s in "$@"; do fx "$s" > "$CASE/fx$i.json"; echo "$CASE/fx$i.json" >> "$CASE/fixtures"; i=$((i + 1)); done
  local cmd="${CMD:-bash $HOOK rearm $URL}" response="${RESP:-}" event="${EVENT:-PostToolUse}"
  if [[ -z "${CMD:-}" ]]; then
    response=$(PR_WATCH_STATE_ROOT="$CASE/state" bash "$HOOK" rearm "$URL") || { echo "Fixture preparation failed: $name"; exit 1; }
  fi
  local input; input=$(jq -nc --arg cmd "$cmd" --arg cwd "$REPO" --arg resp "$response" --arg event "$event" \
    '{tool_input:{command:$cmd},hook_event_name:$event,session_id:"test",cwd:$cwd}
      + (if $event=="PostToolUseFailure" then {error:$resp} else {tool_response:{stdout:$resp}} end)')
  input=$(prepare_event "$input") || { echo "Fixture lifecycle preparation failed: $name"; exit 1; }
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
claim_token() { jq -er '.pending.claim.token' "$D/state.json"; }
ack_round() { local claim; claim=$(claim_token) || return 1; ACK_OUTPUT=$(state_cmd ack "$URL" "$1" "$claim"); }
rearm_input() {
  local response=$1 sid=$2 cmd=$3
  prepare_event "$(jq -nc --arg cmd "$cmd" --arg cwd "$REPO" --arg response "$response" --arg sid "$sid" '{tool_input:{command:$cmd},tool_response:{stdout:$response},hook_event_name:"PostToolUse",session_id:$sid,cwd:$cwd}')"
}
run_hook() {
  OUT=$(PR_WATCH_STATE_ROOT="$CASE/state" PR_WATCH_FIXTURES="$CASE/fixtures" PR_WATCH_INTERVAL=1 PR_WATCH_SETTLE=0 PR_WATCH_QUIET=1 bash "$HOOK" <<<"$1" 2>&1); CODE=$?
  return 0
}
refuses() { if "$@" >/dev/null 2>&1; then return 1; else return 0; fi; }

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
expect "delivery releases polling ownership but keeps claim" jq -e '.watch==null and .pending.claim!=null' "$D/state.json"
input=$(jq -nc --arg cmd "gh pr create --draft" --arg cwd "$REPO" --arg url "$URL" '{tool_input:{command:$cmd},tool_response:{stdout:$url},hook_event_name:"PostToolUse",session_id:"duplicate",cwd:$cwd}')
input=$(prepare_event "$input") || exit 1
OUT=$(PR_WATCH_STATE_ROOT="$CASE/state" PR_WATCH_FIXTURES="$CASE/fixtures" PR_WATCH_INTERVAL=1 PR_WATCH_SETTLE=0 PR_WATCH_QUIET=1 bash "$HOOK" <<<"$input" 2>&1); CODE=$?
expect "automatic arm does not replay pending feedback" test "$CODE" = 0 -a -z "$OUT"
expect "automatic arm preserves round" round_is 1
expect "stop retains pending round" state_cmd stop "$URL"
expect "stopped round is recoverable" pending_has C1
old_claim=$(claim_token)
expect "rearm without operator confirmation refused" refuses state_cmd rearm "$URL"
expect "stopped claim cannot acknowledge" refuses state_cmd ack "$URL" 1 "$old_claim"
response=$(state_cmd rearm "$URL" --previous-handler-stopped)
expect "explicit recovery clears stopped marker" jq -e '.stopped==false and .pending.claim==null' "$D/state.json"
input=$(rearm_input "$response" recovery "bash $HOOK rearm $URL --previous-handler-stopped")
run_hook "$input"
expect "explicit rearm replays same round" has "round 1/6"
expect "replay consumes no additional round" round_is 1
new_claim=$(claim_token)
expect "recovery rotates execution claim" test "$new_claim" != "$old_claim"
expect "stale claim cannot acknowledge recovered round" refuses state_cmd ack "$URL" 1 "$old_claim"
expect "current claim is valid" state_cmd claim "$URL" 1 "$new_claim"
expect "recovery requires external action reconciliation" has "RECOVERY: inspect current commits/diffs"
expect "description edits forbidden" has "Never edit the PR title, description or Test Plan automatically"
expect "acknowledge recovered round" ack_round 1
expect "recovered event now acknowledged" seen_has C1
expect "pending cleared only on ack" jq -e '.pending==null' "$D/state.json"


# Acknowledgement re-arms against current feedback, never repeats acknowledged IDs.
SECOND=$(thread T5 C5 reviewer-new User)
fx "{\"threads\":[$HUMAN,$SECOND]}" >"$CASE/fx0.json"
input=$(rearm_input "$ACK_OUTPUT" recovery "bash $HOOK ack $URL 1 $new_claim")
run_hook "$input"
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
input_a=$(prepare_event "$input_a") || exit 1
input_b=$(prepare_event "$input_b") || exit 1
delayed_b=$(prepare_event "$(jq 'del(.tool_use_id)' <<<"$input_b")") || exit 1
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
# A new session may recover, but a cancelled session's delayed hook is inert.
run_hook "$delayed_b"
expect "delayed hook from cancelled session ignored" test "$CODE" = 0 -a -z "$OUT"
response=$(state_cmd rearm "$URL")
input=$(rearm_input "$response" fresh "bash $HOOK rearm $URL")
run_hook "$input"
expect "stale PID identity permits recovery" has "nothing new"
expect "stale watch is cleared safely" jq -e '.watch==null' "$D/state.json"
expect "recovered watch kept its round and feedback state" jq -e '.round==0 and .seen==[] and .pending==null' "$D/state.json"
response=$(state_cmd rearm "$URL")
input=$(rearm_input "$response" fresh "bash $HOOK rearm $URL")
run_hook "$input"
expect "normal quiet exit clears ownership on repeated arm" jq -e '.watch==null' "$D/state.json"


# Late rearm after stop must not resurrect a watcher; neither can a consumed ticket.
CMD="ls -la" run_case delayed-ticket 0 '[]' -- '{}'
response=$(state_cmd rearm "$URL")
input=$(rearm_input "$response" delayed "bash $HOOK rearm $URL")
expect "stop after rearm command succeeds" state_cmd stop "$URL"
run_hook "$input"
expect "delayed rearm cannot resurrect stopped watch" test "$CODE" = 0 -a -z "$OUT"
expect "stopped state preserved" jq -e '.stopped and .watch==null' "$D/state.json"
response=$(state_cmd rearm "$URL")
input=$(rearm_input "$response" fresh "bash $HOOK rearm $URL")
run_hook "$input"
expect "fresh rearm can restart" has "nothing new"
run_hook "$input"
expect "consumed arm ticket cannot replay" test "$CODE" = 0 -a -z "$OUT"
# The post hook has not started when the session ends; resume must reject its old tool ID.
response=$(state_cmd rearm "$URL")
old_event=$(rearm_input "$response" fresh "bash $HOOK rearm $URL")
expect "end before delayed post" state_cmd kill-session fresh
expect "resume same ID" start_session fresh resume
run_hook "$old_event"
expect "old lifecycle delayed hook ignored after resume" test "$CODE" = 0 -a -z "$OUT"
response=$(state_cmd rearm "$URL")
input=$(rearm_input "$response" fresh "bash $HOOK rearm $URL")
expect "compaction keeps current lifecycle" start_session fresh compact
run_hook "$input"
expect "new lifecycle receives monitoring after compaction" has "nothing new"

# A claimed round is not available to another handler, even though the watcher exited.
run_case active-claim 0 '[]' -- "{\"threads\":[$HUMAN]}"
old_claim=$(claim_token)
expect "plain rearm refuses active claim" refuses state_cmd rearm "$URL"
expect "wrong claim refused" refuses state_cmd ack "$URL" 1 "00000000-0000-0000-0000-000000000000"
expect "session end cancels claim" state_cmd kill-session test
expect "cancelled claim cannot mutate" refuses state_cmd claim "$URL" 1 "$old_claim"
expect "cancelled claim cannot ack" refuses state_cmd ack "$URL" 1 "$old_claim"
expect "cancelled pending item retained" pending_has C1
# Resuming a conversation rotates lifecycle, but never authorizes its stale claim.
expect "resume same session succeeds" start_session test resume
expect "old claim still refused after resume" refuses state_cmd claim "$URL" 1 "$old_claim"
expect "old acknowledgement refused after resume" refuses state_cmd ack "$URL" 1 "$old_claim"
response=$(state_cmd rearm "$URL" --previous-handler-stopped)
input=$(rearm_input "$response" test "bash $HOOK rearm $URL --previous-handler-stopped")
run_hook "$input"
expect "resumed conversation can recover pending round" has "round 1/6"
expect "resumed round claim differs" test "$(claim_token)" != "$old_claim"
expect "resumed claim can acknowledge" ack_round 1

# Cancellation is constant work, independent of the number of contended PR locks.
mkdir -p "$CASE/state/.locks" "$CASE/state/acme_widgets_778"
cp "$D/state.json" "$CASE/state/acme_widgets_778/state.json"
(
  flock -x 8
  flock -x 9
  touch "$CASE/locks-held"
  sleep 4
) 8>"$CASE/state/.locks/acme_widgets_777.lock" 9>"$CASE/state/.locks/acme_widgets_778.lock" &
locker=$!
for ((attempt=0;attempt<100;attempt++)); do [[ -f "$CASE/locks-held" ]] && break; sleep 0.05; done
expect "fixture holds both PR locks" test -f "$CASE/locks-held"
expect "session cancellation does not wait on either lock" timeout 2s env PR_WATCH_STATE_ROOT="$CASE/state" bash "$HOOK" kill-session contended
wait "$locker"

CMD="gh pr create --draft --repo github.com/acme/widgets --head pr-branch --base master" EVENT=PostToolUseFailure RESP="Exit code 1: created $URL but attachment upload failed" run_case partial-create none '[]' -- "{\"threads\":[$HUMAN]}"
expect "partial creation error recovers and arms" has "round 1/6"
expect "partial creation still checks identity" pending_has C1
CMD="gh pr create --draft" EVENT=PostToolUseFailure RESP="Exit code 1: created $URL but attachment upload failed" run_case partial-create-wrong-head none '[]' -- "{\"sha\":\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\",\"threads\":[$HUMAN]}"
expect "partial creation with wrong head refused" has "recovered PR does not match"
CMD="gh pr create --draft" EVENT=PostToolUseFailure RESP="Exit code 1: attachment upload failed" run_case partial-create-no-url none '[]' -- '{}'
expect "missing recovery URL is explicit, not silent" has "without a unique PR URL"
expect "missing URL returns wake status" test "$CODE" = 2
CMD="gh pr create --draft" EVENT=PostToolUseFailure RESP="Exit 1: $URL https://github.com/acme/widgets/pull/778" run_case partial-create-ambiguous none '[]' -- '{}'
expect "ambiguous URL also warns" has "without a unique PR URL"
expect "ambiguous recovery does not query GitHub" test "$CALLS" = 0

run_case overflow-diagnostic 0 '[]' PR_WATCH_QUIET=1 -- '{"overflow":"comments"}'
expect "overflow identifies connection" has "pagination incomplete: comments"

# Cursor fixtures keyed to exact parent node, connection and cursor.
page_file="$ROOT/pages.json"
jq -n --argjson t "$HUMAN" --argjson b "$BOT" --argjson ck "$FAILING" '
  def page($nodes): {nodes:$nodes,pageInfo:{hasNextPage:false,hasPreviousPage:true,endCursor:"end"}};
  [
    {id:"PR777",field:"reviewThreads",cursor:"cursor1",response:{data:{node:{id:"PR777",reviewThreads:page([$t|.comments=page(.comments.nodes)|.comments.pageInfo.hasPreviousPage=false])}}}},
    {id:"T2",field:"comments",cursor:"cursor1",response:{data:{node:{id:"T2",comments:page([$t.comments.nodes[0]])}}}},
    {id:"ROLLUP",field:"contexts",cursor:"cursor1",response:{data:{node:{id:"ROLLUP",contexts:page([$ck])}}}}
  ]' >"$page_file"
run_case paginated-threads 0 '[]' "PR_WATCH_PAGE_FIXTURE=$page_file" -- '{"overflow":"reviewThreads"}'
expect "overflowed review thread page recovered" pending_has C1
expect "new round and claim persisted together" jq -e '.round==.pending.round and (.pending.claim.token|type=="string" and length>0)' "$D/state.json"
run_case paginated-thread-comments 0 '[]' "PR_WATCH_PAGE_FIXTURE=$page_file" -- "{\"threads\":[$BOT],\"overflowThread\":true}"
expect "nested thread comment page recovered" pending_has C1
expect "initial thread comment retained" pending_has C2
run_case paginated-ci 0 '[]' "PR_WATCH_PAGE_FIXTURE=$page_file" -- '{"overflowCI":true}'
expect "overflowed CI page delivered" pending_has check:61
run_case wrong-page-parent 0 '[]' PR_WATCH_QUIET=1 "PR_WATCH_PAGE_FIXTURE=$page_file" -- '{"overflow":"comments"}'
expect "missing page fails closed" has "pagination incomplete: comments"
expect "incomplete page consumes no round" round_is 0

# Fork checkout: verify the destination repo/ref, not origin as the base.
git -C "$REPO" remote set-url origin https://github.com/fork/widgets.git
run_case fork-target 0 '[]' -- "{\"headRepo\":\"fork/widgets\",\"mergeable\":\"CONFLICTING\"}"
expect "fork push ref explicitly named" has "Verified push target: origin refs/heads/pr-branch in fork/widgets"
expect "base remains target repository" has "base: acme/widgets refs/heads/master"
expect "explicit push refspec" has 'git push "origin" HEAD:refs/heads/pr-branch'
expect "no implicit origin base merge" lacks "git fetch origin"
git -C "$REPO" remote set-url origin https://github.com/acme/widgets.git

echo
if (( FAIL == 0 )); then echo "$PASS passed, 0 failed"; else echo "$PASS passed, $FAIL failed  (temp files kept: $ROOT)"; fi
(( FAIL == 0 ))
