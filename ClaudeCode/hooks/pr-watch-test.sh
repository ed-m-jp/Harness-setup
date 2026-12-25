#!/usr/bin/env bash
# Tests for pr-watch.sh: runs the real hook against fake GitHub replies, in a temp folder. Touches no real PR.
# Run in an isolated HOME with both watcher scripts copied into .claude/hooks (see CI).
set -uo pipefail
HOOK="$HOME/.claude/hooks/pr-watch.sh"
SESSION_END="$HOME/.claude/hooks/pr-watch-session-end.sh"
bash -n "$HOOK" && bash -n "$SESSION_END" || exit 1
URL="https://github.com/acme/widgets/pull/777"
ROOT=$(mktemp -d "${TMPDIR:-/tmp}/pr-watch-test.XXXXXXXX") || exit 1
# Normalize macOS temporary-directory symlinks to match git worktree paths.
ROOT=$(cd -- "$ROOT" && pwd -P) || exit 1
PASS=0; FAIL=0
# Clean up only our generated directory on success; retain failing fixtures.
trap '[[ $FAIL == 0 && $ROOT == */pr-watch-test.* && -d "$ROOT" && ! -L "$ROOT" ]] && rm -r -- "$ROOT"' EXIT
REPO="$ROOT/repo"; BRANCH="pr-branch"
git init -q -b "$BRANCH" "$REPO" && git -C "$REPO" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init || exit 1
git -C "$REPO" remote add origin https://github.com/acme/widgets.git || exit 1
SHA=$(git -C "$REPO" rev-parse HEAD) || exit 1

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
state_cmd() { PR_WATCH_STATE_ROOT="$CASE/state" bash "$HOOK" "$@"; }
rearm_input() {
  jq -nc --arg cmd "$3" --arg cwd "$REPO" --arg response "$1" --arg sid "$2" '{tool_input:{command:$cmd},tool_response:{stdout:$response},hook_event_name:"PostToolUse",session_id:$sid,cwd:$cwd}'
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

# Exercise legacy migration with a live PID, a vanished PID and an invalid probe.
CMD="ls -la" run_case legacy-pid 0 '[]' -- '{}'
printf '%s\n' "$$" > "$D/pid"
expect "live legacy process prevents migration" refuses state_cmd rearm "$URL"
expect "live PID leaves legacy state intact" test ! -e "$D/state.json"
mkdir -p "$CASE/python-bin" || exit 1
printf '#!/bin/sh\nexit 1\n' > "$CASE/python-bin/python3"
chmod 700 "$CASE/python-bin/python3"
PATH="$CASE/python-bin:$PATH" expect "Python startup failure prevents migration" refuses state_cmd rearm "$URL"
expect "Python startup failure leaves legacy state intact" test ! -e "$D/state.json"
printf '#!/bin/sh\nexit 0\n' > "$CASE/python-bin/python3"
PATH="$CASE/python-bin:$PATH" expect "successful probe without proof prevents migration" refuses state_cmd rearm "$URL"
expect "missing proof leaves legacy state intact" test ! -e "$D/state.json"
printf '%s\n' 999999999999999999999999999999 > "$D/pid"
expect "inconclusive PID probe prevents migration" refuses state_cmd rearm "$URL"
expect "inconclusive probe leaves legacy state intact" test ! -e "$D/state.json"
bash -c 'exit 0' &
legacy_pid=$!
wait "$legacy_pid"
printf '%s\n' "$legacy_pid" > "$D/pid"
expect "vanished legacy process permits migration" state_cmd rearm "$URL"
expect "legacy migration retains round and history" jq -e '.round==0 and .seen==[] and .watch==null' "$D/state.json"

run_case merged 0 '[]' -- '{"state": "MERGED"}'
expect "exits quietly" test "$CODE" = 0 -a -z "$OUT"
expect "state folder removed" test ! -d "$D"

run_case approved-green 0 '[]' -- "{\"latest\": [$(approved a), $(approved b)], \"checks\": [$PASSING]}"
expect "wakes with approvals + green CI" test "$CODE" = 2
expect "message says approvals and green CI" has "2 current-head approvals and green CI"
expect "approval status does not invoke handler" lacks "/pr-watch-handler"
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
expect "check notification persisted" seen_has "check:61"
expect "check retained in round file" jq -e 'any(.[]; .id=="check:61")' "$D/round-1.json"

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
expect "actionable feedback invokes handler" has "Invoke /pr-watch-handler in this session"
expect "handler receives saved item file" has "$D/round-1.json"
expect "hook no longer embeds remediation procedure" lacks "Handle the feedback in this agent session:"

run_case branch-mismatch 0 '[]' -- "{\"head\": \"someone-elses-branch\", \"threads\": [$HUMAN]}"
expect "tells the agent not to fix" has "isn't checked out"
expect "round not used" round_is 0
expect "comment not marked seen" jq -e '.seen==[]' "$D/state.json"

run_case conflict 0 '[]' -- '{"mergeable": "CONFLICTING"}'
expect "conflict wakes the agent" has "1 merge conflict(s)"
expect "conflict line names the base" has "[conflict] the PR branch conflicts with master"
expect "conflicts use the same handler" has "Invoke /pr-watch-handler in this session"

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

CMD="bash $HOOK rearm $URL" run_case round-cap 6 '[]' -- "{\"threads\": [$HUMAN]}"
expect "no watch after 6 rounds" test "$CODE" = 0 -a -z "$OUT" -a "$CALLS" = 0
expect "ordinary rearm refuses exhausted window" refuses state_cmd rearm "$URL"
expect "ordinary start refuses exhausted window" refuses state_cmd start "$URL"
expect "conditional rearm refuses exhausted window" refuses state_cmd rearm-if-idle "$URL"
expect "conditional start refuses exhausted window" refuses state_cmd start-if-idle "$URL"
OUT=$(state_cmd status); CODE=$?
expect "exhaustion visible in status" has "exhausted=true"
# A new window must preserve notification history and monotonic round file names.
jq '.seen=["C1"]' "$D/state.json" > "$CASE/next.json" && mv "$CASE/next.json" "$D/state.json"
printf '%s\n' '[{"id":"C1"}]' > "$D/round-6.json"
fx "{\"threads\":[$HUMAN,$BOT]}" > "$CASE/fx0.json"
response=$(state_cmd restart "$URL") || exit 1
expect "restart keeps total round and history" jq -e '.round==6 and .window_start==6 and .seen==["C1"]' "$D/state.json"
run_hook "$(rearm_input "$response" test "bash $HOOK restart \"$URL\"")"
expect "quoted restart arms a new window" has "round 1/6 (notification 7)"
expect "prior round file retained" jq -e 'map(.id)==["C1"]' "$D/round-6.json"
expect "new round file contains only unseen feedback" jq -e 'map(.id)==["C2"]' "$D/round-7.json"
expect "restart before exhaustion refused" refuses state_cmd restart "$URL"

run_case quiet 0 '[]' -- "{\"checks\": [$PASSING]}"
expect "quiet stop after the quiet period" has "nothing new"
expect "quiet status does not invoke handler" lacks "/pr-watch-handler"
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
expect "incomplete snapshot is not a correction round" lacks "/pr-watch-handler"
expect "partial result retains state" test -f "$D/state.json"

run_case truncated-query 0 '[]' PR_WATCH_QUIET=1 -- '{"truncated":true}'
expect "truncated pages reported incomplete" has "monitoring incomplete"
expect "truncated result not acknowledged" jq -e '.seen==[]' "$D/state.json"

run_case wrong-sha 0 '[]' -- "{\"sha\":\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\", \"threads\":[$HUMAN]}"
expect "different local head refuses remediation" has "local HEAD differs"
expect "wrong head consumes no round" round_is 0

run_case wrong-repo 0 '[]' -- "{\"headRepo\":\"other/widgets\", \"threads\":[$HUMAN]}"
expect "same branch and SHA in another repository refused" has "checkout push repository or head differs"
expect "wrong repository consumes no round" round_is 0
expect "wrong repository remains unseen" jq -e '.seen==[] and .watch==null' "$D/state.json"
expect "wrong repository never invokes handler" lacks "Invoke /pr-watch-handler"

run_case settled-disappeared 0 '[]' PR_WATCH_QUIET=1 -- "{\"threads\":[$HUMAN]}" '{}'
expect "disappeared feedback does not deliver empty round" round_is 0
expect "disappeared feedback not acknowledged" jq -e '.seen==[]' "$D/state.json"

run_case settled-closed 0 '[]' -- "{\"threads\":[$HUMAN]}" '{"state":"MERGED"}'
expect "closed during settle not delivered" test "$CODE" = 0
expect "closed state removed" test ! -d "$D"

run_case aggregate-pending 0 '[]' PR_WATCH_QUIET=1 -- "{\"latest\":[$(approved a),$(approved b)],\"checks\":[$PASSING],\"rollupState\":\"PENDING\"}"
expect "pending aggregate cannot be reported green" lacks "approvals and green CI"
expect "reports aggregate uncertainty" has "CI is not confirmed green"

run_case changes-requested 0 '[]' PR_WATCH_QUIET=1 -- "{\"latest\":[$(approved a),$(approved b),$(approved c | jq '.state="CHANGES_REQUESTED"')],\"checks\":[$PASSING]}"
expect "latest human change request prevents readiness" lacks "approvals and green CI"

run_case notification-recovery 0 '[]' -- "{\"threads\":[$HUMAN]}"
expect "notification recorded" seen_has C1
expect "poll released after wake" jq -e '.watch==null' "$D/state.json"
expect "round evidence retained" jq -e 'any(.[]; .id=="C1")' "$D/round-1.json"
OUT=$(PR_WATCH_FIXTURES="$CASE/fixtures" state_cmd peek "$URL" --all); CODE=$?
expect "agent can recover notified feedback" has C1
expect "peek preserves round" round_is 1
response=$(state_cmd rearm "$URL")
run_hook "$(rearm_input "$response" test "bash $HOOK rearm $URL")"
expect "rearm suppresses duplicate notification" has "nothing new"
SECOND=$(thread T5 C5 reviewer-new User)
fx "{\"threads\":[$HUMAN,$SECOND]}" >"$CASE/fx0.json"
response=$(state_cmd rearm "$URL")
run_hook "$(rearm_input "$response" test "bash $HOOK rearm $URL")"
expect "new feedback delivered" has "round 2/6"
expect "only new item delivered" jq -e 'map(.id)==["C5"]' "$D/round-2.json"
expect "new round routes to handler" has "Invoke /pr-watch-handler in this session"
expect "missing handler requires safe stop" has "If the skill is unavailable, report that and retain the round for recovery"
expect "notification includes observed checkout" has "Observed checkout:"

# A normal push after remediation re-arms the same hook, with no lifecycle setup.
mkdir -p "$ROOT/push-bin"
cat >"$ROOT/push-bin/gh" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == pr && "$2" == list && "$3" == --head && "$4" == "${PR_WATCH_TEST_BRANCH:-pr-branch}" ]] || exit 99
if [[ "${PR_WATCH_TEST_LOOKUP_FAIL:-0}" == 1 ]]; then
  printf 'lookup attempted\n' > "$PR_WATCH_TEST_LOOKUP_LOG"
  exit 1
fi
sha=$(git rev-parse --verify "refs/heads/$4") || exit 1
jq -nc --arg branch "$4" --arg sha "${PR_WATCH_TEST_HEAD_SHA:-$sha}" --arg owner "${PR_WATCH_TEST_HEAD_OWNER:-acme}" \
  --argjson count "${PR_WATCH_TEST_PR_COUNT:-1}" \
  '[range($count) | {url:"https://github.com/acme/widgets/pull/\(777+.)",state:"OPEN",headRefName:$branch,headRefOid:$sha,headRepository:{name:"widgets"},headRepositoryOwner:{login:$owner}}]'
EOF
chmod 700 "$ROOT/push-bin/gh"
THIRD=$(thread T6 C6 reviewer-later User)
fx "{\"threads\":[$HUMAN,$SECOND,$THIRD]}" >"$CASE/fx0.json"
PATH="$ROOT/push-bin:$PATH" run_hook "$(rearm_input "" test "git push origin HEAD:refs/heads/pr-branch")"
expect "push automatically re-arms" has "round 3/6"
expect "push round only new item" jq -e 'map(.id)==["C6"]' "$D/round-3.json"
expect "push retains notification history" jq -e '.seen|sort==["C1","C5","C6"]' "$D/state.json"

# A failed implicit lookup cannot establish monitoring. Keep unrelated push
# hooks quiet; the delivery caller verifies the known PR and recovers explicitly.
CUR="push-lookup-failure"
FOURTH=$(thread T7 C7 reviewer-next User)
fx "{\"threads\":[$HUMAN,$SECOND,$THIRD,$FOURTH]}" >"$CASE/fx0.json"
before=$(cat "$D/state.json")
PATH="$ROOT/push-bin:$PATH" PR_WATCH_TEST_LOOKUP_FAIL=1 PR_WATCH_TEST_LOOKUP_LOG="$CASE/lookup-failed" run_hook "$(rearm_input "" test "git push origin HEAD:refs/heads/pr-branch")"
expect "implicit lookup was attempted and failed" test -s "$CASE/lookup-failed"
expect "unavailable implicit lookup remains quiet" test "$CODE" = 0 -a -z "$OUT"
expect "failed lookup preserves state and notification history" test "$(cat "$D/state.json")" = "$before"
OUT=$(state_cmd status); CODE=$?
expect "known PR is reported unarmed" has "$URL round=3 window=3/6 exhausted=false stopped=false armed=false"
response=$(state_cmd rearm-if-idle "$URL") || exit 1
run_hook "$(rearm_input "$response" test "bash $HOOK rearm-if-idle \"$URL\"")"
expect "conditional recovery delivers next notification" has "round 4/6"
expect "recovery delivers only unseen feedback" jq -e 'map(.id)==["C7"]' "$D/round-4.json"
expect "recovery retains previous notification history" jq -e '.seen|sort==["C1","C5","C6","C7"]' "$D/state.json"


CMD="ls -la" run_case overlapping 0 '[]' -- '{}'
# Prepare recovery while idle; let the real asynchronous owner register before
# exercising both the stale status decision and the already accepted command.
OUT=$(state_cmd status); CODE=$?
expect "pre-recovery status is idle" has "$URL round=0 window=0/6 exhausted=false stopped=false armed=false"
conditional_response=$(state_cmd rearm-if-idle "$URL") || exit 1
input_a=$(rearm_input "$URL" owner "gh pr create --draft")
input_b=$(rearm_input "$URL" other "gh pr create --draft")
PR_WATCH_STATE_ROOT="$CASE/state" PR_WATCH_FIXTURES="$CASE/fixtures" PR_WATCH_INTERVAL=1 PR_WATCH_SETTLE=0 PR_WATCH_QUIET=30 PR_WATCH_MAX_ARM=40 bash "$HOOK" <<<"$input_a" >"$CASE/owner.log" 2>&1 &
owner_pid=$!
token=""
for (( attempt=0; attempt<100; attempt++ )); do
  token=$(jq -r '.watch.token // ""' "$D/state.json" 2>/dev/null || true)
  [[ -n "$token" ]] && break
  sleep 0.05
done
expect "owner armed with UUIDv4 token" jq -e '.watch.token | test("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")' "$D/state.json"
run_hook "$input_b"
expect "other automatic arm quiet" test "$CODE" = 0 -a -z "$OUT"
expect "other arm cannot replace owner" jq -e --arg token "$token" '.watch.token==$token and .watch.session=="owner"' "$D/state.json"
expect "conditional recovery rejects ownership acquired after status" refuses state_cmd rearm-if-idle "$URL"
expect "conditional new start also rejects existing ownership" refuses state_cmd start-if-idle "$URL"
run_hook "$(rearm_input "$conditional_response" owner "bash $HOOK rearm-if-idle \"$URL\"")"
expect "delayed conditional registration remains quiet" test "$CODE" = 0 -a -z "$OUT"
expect "conditional recovery preserves registered token even in same session" jq -e --arg token "$token" '.watch.token==$token and .watch.session=="owner"' "$D/state.json"
expect "unrelated session end succeeds" state_cmd kill-session other
expect "unrelated session keeps owner" jq -e --arg token "$token" '.watch.token==$token' "$D/state.json"
# Run the actual SessionEnd hook with a fake, read-only gh. The detached
# prune must remove closed state but preserve open state and another owner.
closed="$CASE/state/acme_widgets_778"
other="$CASE/state/acme_widgets_779"
mkdir -p "$closed" "$other" "$CASE/session-end-bin" || exit 1
jq '.url="https://github.com/acme/widgets/pull/778"|.watch=null' "$D/state.json" > "$closed/state.json"
jq '.url="https://github.com/acme/widgets/pull/779"|.watch.session="other"' "$D/state.json" > "$other/state.json"
cat > "$CASE/session-end-bin/gh" <<'EOF'
#!/usr/bin/env bash
# Exact read-only command; all other calls fail without network access.
[[ $# == 9 && "$1" == pr && "$2" == view && "$4" == --repo && "$5" == github.com/acme/widgets && "$6" == --json && "$7" == state && "$8" == --jq && "$9" == .state ]] || exit 99
case "$3" in
  https://github.com/acme/widgets/pull/777) echo OPEN ;;
  https://github.com/acme/widgets/pull/778) echo MERGED ;;
  *) exit 99 ;;
esac
EOF
chmod 700 "$CASE/session-end-bin/gh"
PR_WATCH_STATE_ROOT="$CASE/state" PATH="$CASE/session-end-bin:$PATH" bash "$SESSION_END" <<<'{"session_id":"owner"}'
CODE=$?
expect "actual SessionEnd hook launches cleanup" test "$CODE" = 0
wait "$owner_pid"; CODE=$?
expect "cancelled owner exits quietly" test "$CODE" = 0
for (( attempt=0; attempt<200; attempt++ )); do
  [[ ! -d "$closed" ]] && break
  sleep 0.05
done
expect "detached prune removes merged state" test ! -d "$closed"
expect "session end keeps open PR round" jq -e '.watch==null and .round==0' "$D/state.json"
expect "session end preserves another owner" jq -e '.watch.session=="other" and .round==0' "$other/state.json"
response=$(state_cmd rearm "$URL")
run_hook "$(rearm_input "$response" owner "bash $HOOK rearm $URL")"
expect "resumed session can monitor" has "nothing new"
expect "normal exit releases owner" jq -e '.watch==null' "$D/state.json"
response=$(state_cmd rearm "$URL")
run_hook "$(rearm_input "$response" owner "bash $HOOK rearm \"$URL\"")"
expect "double-quoted rearm starts polling" has "nothing new"
response=$(state_cmd rearm "$URL")
run_hook "$(rearm_input "$response" owner "bash $HOOK rearm '$URL'")"
expect "single-quoted rearm starts polling" has "nothing new"
response=$(state_cmd rearm "$URL")
expect "stop succeeds" state_cmd stop "$URL"
run_hook "$(rearm_input "$response" owner "bash $HOOK rearm $URL")"
expect "late rearm after stop quiet" test "$CODE" = 0 -a -z "$OUT"
expect "stopped state retained" jq -e '.stopped and .watch==null' "$D/state.json"

# Stop arrives after an idle observation / accepted conditional command.
response=$(state_cmd rearm "$URL") || exit 1
OUT=$(state_cmd status); CODE=$?
expect "operator explicitly restored idle window" has "stopped=false armed=false"
conditional_response=$(state_cmd rearm-if-idle "$URL") || exit 1
expect "stop after conditional preparation succeeds" state_cmd stop "$URL"
expect "conditional recovery rejects new stop" refuses state_cmd rearm-if-idle "$URL"
expect "conditional start also rejects stop" refuses state_cmd start-if-idle "$URL"
run_hook "$(rearm_input "$conditional_response" owner "bash $HOOK rearm-if-idle '$URL'")"
expect "delayed conditional hook respects stop" test "$CODE" = 0 -a -z "$OUT"
expect "stop and history preserved" jq -e '.stopped and .watch==null and .round==0 and .seen==[]' "$D/state.json"

# Only an authorized new watch may create missing state.
CMD="ls -la" run_case conditional-new none '[]' -- '{}'
expect "conditional rearm cannot create unknown state" refuses state_cmd rearm-if-idle "$URL"
expect "unknown watch state not created" test ! -e "$D/state.json"
response=$(state_cmd start-if-idle "$URL") || exit 1
run_hook "$(rearm_input "$response" test "bash $HOOK start-if-idle \"$URL\"")"
expect "conditional new watch polls" has "nothing new"
expect "new watch retains initial history" jq -e '.watch==null and .round==0 and .seen==[]' "$D/state.json"

CMD="gh pr create --draft" EVENT=PostToolUseFailure RESP="attachment failed $URL" run_case partial-create none '[]' -- '{}'
expect "partial creation reported" has "creation partially failed"
expect "agent told to verify" has "start monitoring explicitly"
expect "partial creation no GitHub calls" test "$CALLS" = 0
CMD="gh pr create --draft" EVENT=PostToolUseFailure RESP="attachment failed" run_case missing-url none '[]' -- '{}'
expect "missing URL explicit" has "no unique PR URL"
expect "missing URL wakes agent" test "$CODE" = 2
CMD="gh pr create --draft" EVENT=PostToolUseFailure RESP="$URL https://github.com/acme/widgets/pull/778" run_case ambiguous-url none '[]' -- '{}'
expect "ambiguous URL explicit" has "no unique PR URL"
expect "ambiguous URL no GitHub calls" test "$CALLS" = 0
run_case overflow-nested 0 '[]' PR_WATCH_QUIET=1 -- "{\"threads\":[$HUMAN],\"overflowThread\":true}"
expect "nested overflow reported" has "monitoring incomplete"
expect "overflow no round" round_is 0
run_case overflow-ci 0 '[]' PR_WATCH_QUIET=1 -- "{\"checks\":[$FAILING],\"overflowCI\":true}"
expect "CI overflow reported" has "including pagination"
expect "CI overflow no round" round_is 0
git -C "$REPO" remote set-url origin https://github.com/fork/widgets.git
run_case fork-head 0 '[]' -- "{\"headRepo\":\"fork/widgets\",\"threads\":[$HUMAN]}"
expect "fork head repository is passed as data" has '"headRepository":"fork/widgets"'
expect "base repository is identified by PR URL" has "$URL"
expect "base ref is passed as data" has '"baseRefName":"master"'
git -C "$REPO" remote set-url origin https://github.com/acme/widgets.git
run_case plugin-handler 0 '[]' "CLAUDE_PLUGIN_ROOT=$ROOT/plugin with spaces" -- "{\"threads\":[$HUMAN]}"
expect "plugin hook wakes namespaced handler" has "Invoke /harness:pr-watch-handler in this session"
expect "plugin notification preserves round evidence" jq -e 'map(.id)==["C1"]' "$D/round-1.json"
# Restore local worktree scenarios without relaxing head validation.
WT="$ROOT/worktree with spaces"
git -C "$REPO" worktree add -q -b wt-branch "$WT" || exit 1
git -C "$WT" -c user.name=t -c user.email=t@t commit -q --allow-empty -m worktree || exit 1
WT_SHA=$(git -C "$WT" rev-parse HEAD) || exit 1
git -C "$WT" config branch.wt-branch.remote origin
git -C "$WT" config branch.wt-branch.merge refs/heads/wt-branch
WT_SPEC="{\"head\":\"wt-branch\",\"sha\":\"$WT_SHA\",\"threads\":[$HUMAN]}"
run_case worktree-elsewhere 0 '[]' -- "$WT_SPEC"
expect "linked checkout found" has "round 1/6"
expect "wake names linked checkout" has "$(printf 'Observed checkout: %q' "$WT")"
expect "worktree feedback persisted" seen_has C1
run_case worktree-delivery-wrong-repo 0 '[]' -- "{\"head\":\"wt-branch\",\"sha\":\"$WT_SHA\",\"headRepo\":\"other/widgets\",\"threads\":[$HUMAN]}"
expect "linked checkout with wrong repository refused" has "checkout push repository or head differs"
expect "wrong linked repository consumes no round" round_is 0
expect "wrong linked repository feedback remains unseen" jq -e '.seen==[] and .watch==null' "$D/state.json"
expect "wrong linked repository never invokes handler" lacks "Invoke /pr-watch-handler"

# A linked branch can push to a different repository from the session branch.
git -C "$WT" remote add fork git@github.com:fork/widgets.git || exit 1
git -C "$WT" config branch.wt-branch.pushRemote fork || exit 1
run_case worktree-fork-head 0 '[]' -- "{\"head\":\"wt-branch\",\"sha\":\"$WT_SHA\",\"headRepo\":\"fork/widgets\",\"threads\":[$HUMAN]}"
expect "branch-specific fork push remote accepted" has "round 1/6"
expect "fork notification names linked checkout" has "$(printf 'Observed checkout: %q' "$WT")"
run_case worktree-push-remote-mismatch 0 '[]' -- "$WT_SPEC"
expect "branch-specific push remote takes precedence over origin" has "checkout push repository or head differs"
expect "remote override mismatch remains unseen" jq -e '.round==0 and .seen==[] and .watch==null' "$D/state.json"
git -C "$WT" remote set-url --add --push fork git@github.com:fork/widgets.git || exit 1
git -C "$WT" remote set-url --add --push fork git@github.com:other/widgets.git || exit 1
run_case worktree-ambiguous-push-urls 0 '[]' -- "{\"head\":\"wt-branch\",\"sha\":\"$WT_SHA\",\"headRepo\":\"fork/widgets\",\"threads\":[$HUMAN]}"
expect "multiple push destinations refused" has "checkout push repository unavailable or ambiguous"
expect "ambiguous push destinations remain unseen" jq -e '.round==0 and .seen==[] and .watch==null' "$D/state.json"
git -C "$WT" config --unset branch.wt-branch.pushRemote || exit 1
git -C "$WT" remote remove fork || exit 1
run_case worktree-wrong-sha 0 '[]' -- "{\"head\":\"wt-branch\",\"sha\":\"$SHA\",\"threads\":[$HUMAN]}"
expect "stale linked checkout refused" has "local HEAD differs"
expect "stale checkout consumes no round" round_is 0
expect "stale feedback remains unseen" jq -e '.seen==[]' "$D/state.json"

CMD="git push -u origin wt-branch" run_case worktree-named-push 0 '[]' PATH="$ROOT/push-bin:$PATH" PR_WATCH_TEST_BRANCH=wt-branch -- "$WT_SPEC"
expect "named branch push selects its PR" has "round 1/6"
expect "named push wakes linked checkout" has "$(printf 'Observed checkout: %q' "$WT")"
CMD="cd \"$WT\" && git push" run_case worktree-cd-push 0 '[]' PATH="$ROOT/push-bin:$PATH" PR_WATCH_TEST_BRANCH=wt-branch -- "$WT_SPEC"
expect "quoted cd push resolves actual checkout" has "$(printf 'Observed checkout: %q' "$WT")"
CMD="git -C \"$WT\" push origin HEAD:refs/heads/wt-branch" run_case worktree-git-c 0 '[]' PATH="$ROOT/push-bin:$PATH" PR_WATCH_TEST_BRANCH=wt-branch -- "$WT_SPEC"
expect "quoted git -C push resolves actual checkout" has "$(printf 'Observed checkout: %q' "$WT")"

CMD="git push -u origin wt-branch" run_case worktree-no-pr 0 '[]' PATH="$ROOT/push-bin:$PATH" PR_WATCH_TEST_BRANCH=wt-branch PR_WATCH_TEST_PR_COUNT=0 -- "$WT_SPEC"
expect "no matching PR leaves state alone" test "$CODE" = 0 -a "$CALLS" = 0
CMD="git push -u origin wt-branch" run_case worktree-ambiguous-pr 0 '[]' PATH="$ROOT/push-bin:$PATH" PR_WATCH_TEST_BRANCH=wt-branch PR_WATCH_TEST_PR_COUNT=2 -- "$WT_SPEC"
expect "multiple matching PRs do not arm" test "$CODE" = 0 -a "$CALLS" = 0
CMD="git push -u origin wt-branch" run_case worktree-wrong-repo 0 '[]' PATH="$ROOT/push-bin:$PATH" PR_WATCH_TEST_BRANCH=wt-branch PR_WATCH_TEST_HEAD_OWNER=other -- "$WT_SPEC"
expect "same branch and SHA in another repository do not arm" test "$CODE" = 0 -a "$CALLS" = 0
CMD="git push -u origin wt-branch" run_case worktree-wrong-head 0 '[]' PATH="$ROOT/push-bin:$PATH" PR_WATCH_TEST_BRANCH=wt-branch PR_WATCH_TEST_HEAD_SHA="$SHA" -- "$WT_SPEC"
expect "different PR head SHA does not arm" test "$CODE" = 0 -a "$CALLS" = 0
CMD="git push origin wt-branch pr-branch" run_case multi-ref-push 0 '[]' PATH="$ROOT/push-bin:$PATH" PR_WATCH_TEST_BRANCH=wt-branch -- "$WT_SPEC"
expect "multi-ref push does not guess" test "$CODE" = 0 -a "$CALLS" = 0
CMD="git push origin wt-branch && echo done" run_case compound-push 0 '[]' PATH="$ROOT/push-bin:$PATH" PR_WATCH_TEST_BRANCH=wt-branch -- "$WT_SPEC"
expect "unsupported compound push does not guess" test "$CODE" = 0 -a "$CALLS" = 0

echo "$PASS passed, $FAIL failed"
(( FAIL == 0 ))
