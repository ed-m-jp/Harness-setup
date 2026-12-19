#!/usr/bin/env bash
# Watches a PR for new review comments and wakes the agent with them (asyncRewake hook: exit 2 = wake).
# Hook mode (no args, hook JSON on stdin): arms on gh pr create, on git push to a watched PR, and on "pr-watch.sh start|rearm <url>".
# CLI: pr-watch.sh start|rearm|stop|peek <pr-url>, pr-watch.sh status, pr-watch.sh kill-session <session_id>.
set -uo pipefail

STATE_ROOT="${PR_WATCH_STATE_ROOT:-$HOME/.claude/state/pr-watch}"   # tests point this at a temp folder
INTERVAL="${PR_WATCH_INTERVAL:-120}"      # seconds between polls
QUIET="${PR_WATCH_QUIET:-1800}"           # stop after this long with nothing new
SETTLE="${PR_WATCH_SETTLE:-60}"           # wait for the rest of a review batch before waking
MAX_ROUNDS="${PR_WATCH_MAX_ROUNDS:-6}"
APPROVALS="${PR_WATCH_APPROVALS:-2}"
MAX_CI_WAIT="${PR_WATCH_MAX_CI_WAIT:-900}"   # longest wait for the rest of CI once a check has failed
MAX_ARM="${PR_WATCH_MAX_ARM:-3600}"         # stop before the hook's 3900 s timeout
SELF="$HOME/.claude/hooks/pr-watch.sh"
mkdir -p "$STATE_ROOT"

parse_url() {
  [[ "$1" =~ ^https://github\.com/([^/]+)/([^/]+)/pull/([0-9]+) ]] || return 1
  OWNER=${BASH_REMATCH[1]}; REPO=${BASH_REMATCH[2]}; NUM=${BASH_REMATCH[3]}
  URL="https://github.com/$OWNER/$REPO/pull/$NUM"
  DIR="$STATE_ROOT/${OWNER}_${REPO}_${NUM}"
}

me() {
  [[ -s "$STATE_ROOT/me" ]] || gh api user --jq .login > "$STATE_ROOT/me" 2>/dev/null
  cat "$STATE_ROOT/me"
}

fetch() {
  if [[ -n "${PR_WATCH_FIXTURES:-}" ]]; then   # tests: replay fake GitHub replies listed in this file, one per call, the last one repeats
    local n fx; n=$(cat "$STATE_ROOT/.calls" 2>/dev/null || echo 0); echo $((n + 1)) > "$STATE_ROOT/.calls"
    fx=$(sed -n "$((n + 1))p" "$PR_WATCH_FIXTURES"); [[ -n "$fx" ]] || fx=$(tail -n 1 "$PR_WATCH_FIXTURES")
    cat "$fx"; return
  fi
  gh api graphql -F owner="$OWNER" -F repo="$REPO" -F num="$NUM" -f query='
query($owner:String!,$repo:String!,$num:Int!){repository(owner:$owner,name:$repo){pullRequest(number:$num){
  state headRefName baseRefName mergeable
  commits(last:1){nodes{commit{oid statusCheckRollup{contexts(first:100){nodes{__typename
    ... on CheckRun{databaseId name status conclusion detailsUrl checkSuite{app{slug}}}
    ... on StatusContext{context state targetUrl}}}}}}}
  latestReviews(first:50){nodes{state author{login __typename}}}
  reviews(last:100){nodes{id state body url author{login __typename}}}
  comments(last:100){nodes{id body url author{login __typename}}}
  reviewThreads(first:100){nodes{id isResolved path line comments(first:100){nodes{id body url author{login __typename}}}}}
}}}'
}

# New, unseen comments not written by me: unresolved thread comments, review bodies, human conversation comments.
new_items() {
  jq --arg me "$(me)" --slurpfile seen "$DIR/seen.json" "$CHECKS_JQ"'
    def who: (.author.login // "ghost");
    def bot: ((.author.__typename // "") == "Bot") or (who | endswith("[bot]"));
    def clean: gsub("<!--[\\s\\S]*?-->"; "");
    ($seen[0]) as $s
    | .data.repository.pullRequest as $pr
    | [ $pr.reviewThreads.nodes[] | select(.isResolved | not) | . as $t | .comments.nodes[]
        | select(who != $me and (.id | IN($s[]) | not))
        | {kind: "thread", thread: $t.id, id, path: $t.path, line: $t.line, author: who, bot: bot, url, body: (.body | clean)} ]
    + [ $pr.reviews.nodes[] | select(who != $me and (.body | length) > 0 and (.id | IN($s[]) | not))
        | {kind: "review", id, state, author: who, bot: bot, url, body: (.body | clean)} ]
    + [ $pr.comments.nodes[] | select(who != $me and (bot | not) and (.id | IN($s[]) | not))
        | {kind: "comment", id, author: who, bot: false, url, body: (.body | clean)} ]
    + [ failed_checks[] | select(.id | IN($s[]) | not) ]
    + [ select($pr.mergeable == "CONFLICTING")
        | {kind: "conflict", id: "conflict:\($pr.commits.nodes[0].commit.oid)", base: $pr.baseRefName}
        | select(.id | IN($s[]) | not) ]'
}

# Shared jq: checks on the PR's latest commit. CodeRabbit's own check is skipped (its findings come as comments).
CHECKS_JQ='
  def checks: (.data.repository.pullRequest.commits.nodes[0].commit) as $c
    | (($c.statusCheckRollup.contexts.nodes) // [])[]
    | select((.checkSuite.app.slug // "") != "coderabbitai")
    | . + {sha: $c.oid};
  def failed_checks: [ checks
    | if .__typename == "CheckRun" then
        select(.status == "COMPLETED" and (.conclusion | IN("FAILURE", "TIMED_OUT", "STARTUP_FAILURE", "ACTION_REQUIRED")))
        | {kind: "check", id: "check:\(.databaseId)", name, conclusion, url: .detailsUrl, sha}
      else
        select(.state | IN("FAILURE", "ERROR"))
        | {kind: "check", id: "status:\(.sha):\(.context)", name: .context, conclusion: .state, url: .targetUrl, sha}
      end ];
  def pending_checks: [ checks
    | select((.__typename == "CheckRun" and .status != "COMPLETED") or (.__typename == "StatusContext" and (.state | IN("PENDING", "EXPECTED")))) ]
    | length;'

pending() { jq "$CHECKS_JQ pending_checks"; }
failing() { jq "$CHECKS_JQ failed_checks | length"; }

approvals() {
  jq '[.data.repository.pullRequest.latestReviews.nodes[]
       | select(.state == "APPROVED" and (.author.__typename // "") != "Bot")
       | .author.login] | unique | length'
}

reset_state() {
  mkdir -p "$DIR"
  echo '[]' > "$DIR/seen.json"; echo 0 > "$DIR/round"; echo "$URL" > "$DIR/url"
  rm -f "$DIR/stopped" "$DIR"/round-*.json
}

# Deletes one PR's state folder: files first, then the empty folder (never rm -rf).
remove_state() {
  [[ "$DIR" == "$STATE_ROOT"/?* && -d "$DIR" ]] || return 0
  rm -f -- "$DIR"/* && rmdir -- "$DIR"
}

kill_watcher() {
  local pid; pid=$(cat "$DIR/pid" 2>/dev/null) || return 0
  [[ -n "$pid" ]] && kill "$pid" 2>/dev/null
  rm -f "$DIR/pid"
}

deliver() { # $1 = new items JSON, $2 = approvals, $3 = PR head branch
  local round items_file branch wd ncom nchk ncon
  wd=$(cat "$DIR/cwd" 2>/dev/null)
  branch=$([[ -n "$wd" ]] && git -C "$wd" rev-parse --abbrev-ref HEAD 2>/dev/null)
  if [[ -n "$3" && -n "$branch" && "$branch" != "$3" ]]; then
    echo "PR review watch: $URL has $(jq length <<<"$1") new item(s), but its branch $3 isn't checked out in $wd (it's on $branch). Don't fix anything and don't switch branches: tell Edward in one line. Once he's back on $3: bash $SELF rearm $URL" >&2
    exit 2
  fi
  round=$(( $(cat "$DIR/round") + 1 )); echo "$round" > "$DIR/round"
  items_file="$DIR/round-$round.json"
  jq . <<<"$1" > "$items_file"
  jq -s '.[0] + [.[1][].id] | unique' "$DIR/seen.json" "$items_file" > "$DIR/seen.tmp" && mv "$DIR/seen.tmp" "$DIR/seen.json"
  ncom=$(jq '[.[] | select(.kind != "check" and .kind != "conflict")] | length' <<<"$1")
  nchk=$(jq '[.[] | select(.kind == "check")] | length' <<<"$1")
  ncon=$(jq '[.[] | select(.kind == "conflict")] | length' <<<"$1")
  {
    echo "PR review watch: round $round/$MAX_ROUNDS on $URL ($2 approval(s)). $ncom new comment(s), $nchk failing check(s), $ncon merge conflict(s); full text in $items_file"
    jq -r '.[] | if .kind == "check" then "- [check] \(.name): \(.conclusion) \(.url)"
      elif .kind == "conflict" then "- [conflict] the PR branch conflicts with \(.base)"
      else "- [\(.kind), \(if .bot then "bot" else "HUMAN" end)] \(.author)\(if .path then " \(.path):\(.line // "?")" else "" end)\(if .thread then " thread=\(.thread)" else "" end) \(.url)\n  \(.body | gsub("<[^>]*>"; " ") | gsub("&nbsp;"; " ") | gsub("\\s+"; " ") | .[0:300])" end' <<<"$1"
    cat <<EOF
Handle them now:
- Comments: read the full text and check each one against the code before deciding. Fix the valid ones; don't apply a suggestion just because a reviewer made it.
- Bot threads (CodeRabbit and other bots): fix, then reply and resolve the thread yourself. Not worth fixing: reply on the thread with the reason and resolve it.
- HUMAN threads and comments: never reply, react, resolve or post anything. Fix the code when it's worth it; either way write Edward a draft reply (with the commit SHA when you fixed it, the reason when you didn't).
- Failing checks: the number at the end of a check URL (/runs/<id>) is the Actions job id: gh api repos/$OWNER/$REPO/actions/jobs/<id> --jq .run_id gives the run, then gh run view <run-id> --repo $OWNER/$REPO --log-failed. No log available: reproduce it locally. Fix it only if this PR's change caused it, and rerun that check locally where it's cheap (linters, PHPStan, the failing test file). Looks flaky: re-run it once with gh run rerun <run-id> --repo $OWNER/$REPO --failed. Fails on master too, or unrelated to the PR: leave it and tell Edward.
- Merge conflict: git fetch origin <base> and git merge origin/<base> on the PR branch (never rebase: force pushes are blocked). Resolve the conflicts, run the tests and linters for the files involved, commit the merge and push. If a conflict changes logic you can't resolve with confidence (both sides changing the same behaviour), abort the merge (git merge --abort) and tell Edward which files and why.
- Commit only the files you changed for this round (never git add -A, no Co-Authored-By trailer), short imperative message, and push to the PR branch. The push re-arms this watcher.
- If you push nothing this round (only a re-run or replies), re-arm by hand: bash $SELF rearm $URL
- Never mark the PR ready for review, never merge the PR.
- End the round with a short summary for Edward, one line per comment, failing check and conflict: fixed (SHA), or not fixed and why. Put each HUMAN draft reply under its line.
EOF
    (( round >= MAX_ROUNDS )) && echo "This is the last round ($MAX_ROUNDS max): handle it, then stop and summarise for Edward what is left. The watcher will not re-arm."
  } >&2
  exit 2
}

watch_loop() {
  echo $$ > "$DIR/pid"
  local armed quiet_from now data state appr pend fail head new ncom fail_since=""
  armed=$(date +%s); quiet_from=$armed
  while :; do
    [[ -f "$DIR/stopped" ]] && exit 0
    [[ "$(cat "$DIR/pid" 2>/dev/null)" == "$$" ]] || exit 0   # a newer watcher replaced this one
    now=$(date +%s)
    if data=$(fetch 2>/dev/null); then
      state=$(jq -r '.data.repository.pullRequest.state' <<<"$data")
      if [[ "$state" != OPEN ]]; then remove_state; exit 0; fi
      appr=$(approvals <<<"$data"); pend=$(pending <<<"$data"); fail=$(failing <<<"$data")
      head=$(jq -r '.data.repository.pullRequest.headRefName' <<<"$data")
      (( pend > 0 )) && quiet_from=$now   # the quiet timer only runs while CI is idle
      new=$(new_items <<<"$data")
      # Approvals end the watch only once nothing new is left to hand over.
      if (( appr >= APPROVALS && pend == 0 && fail == 0 )) && [[ "$new" == "[]" ]] && [[ "$(jq -r '.data.repository.pullRequest.mergeable' <<<"$data")" != CONFLICTING ]]; then
        touch "$DIR/stopped"; rm -f "$DIR/pid"
        echo "PR review watch: $URL has $appr approvals and green CI, watcher stopped. Tell Edward; don't mark it ready or merge." >&2
        exit 2
      fi
      ncom=$(jq '[.[] | select(.kind != "check")] | length' <<<"$new")
      if [[ "$(jq length <<<"$new")" != 0 ]]; then
        [[ -z "$fail_since" ]] && fail_since=$now
        # Comments go out at once; failures wait for the rest of CI (15 min at most) so they share one round.
        if (( ncom > 0 || pend == 0 || now - fail_since >= MAX_CI_WAIT )); then
          sleep "$SETTLE"
          data=$(fetch 2>/dev/null) && new=$(new_items <<<"$data") && appr=$(approvals <<<"$data")
          rm -f "$DIR/pid"
          deliver "$new" "$appr" "$head"
        fi
      fi
    fi
    if (( now - quiet_from >= QUIET || now - armed >= MAX_ARM )); then
      rm -f "$DIR/pid"
      echo "PR review watch: nothing new on $URL for $(( (now - quiet_from) / 60 )) min ($(cat "$DIR/round") round(s) so far), watcher stopped. Tell Edward in one line. It re-arms on the next push, or: bash $SELF rearm $URL" >&2
      exit 2
    fi
    sleep "$INTERVAL"
  done
}

arm() { # $1 = url, $2 = session id, $3 = working folder
  parse_url "$1" || exit 0
  [[ -d "$DIR" ]] || exit 0
  [[ -f "$DIR/stopped" ]] && exit 0
  (( $(cat "$DIR/round") >= MAX_ROUNDS )) && exit 0
  echo "$2" > "$DIR/session"
  [[ -n "${3:-}" ]] && echo "$3" > "$DIR/cwd"
  watch_loop
}

hook_mode() {
  local input cmd event session cwd url
  input=$(cat)
  cmd=$(jq -r '.tool_input.command // ""' <<<"$input")
  event=$(jq -r '.hook_event_name // "PostToolUse"' <<<"$input")
  session=$(jq -r '.session_id // ""' <<<"$input")
  cwd=$(jq -r '.cwd // "."' <<<"$input")
  if [[ "$cmd" == *"gh pr create"* ]]; then
    url=$(jq -r 'del(.tool_input) | tostring' <<<"$input" | grep -oE 'https://github\.com/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+/pull/[0-9]+' | head -1)
    parse_url "$url" || exit 0
    kill_watcher; reset_state
    arm "$URL" "$session" "$cwd"
  elif [[ "$cmd" =~ pr-watch\.sh[[:space:]]+(start|rearm)[[:space:]]+(https://github\.com/[^[:space:]\"\']+) ]]; then
    [[ "$event" == PostToolUse ]] || exit 0
    arm "${BASH_REMATCH[2]}" "$session" "$cwd"
  elif [[ "$cmd" == *git* && "$cmd" =~ [[:space:]]push([[:space:]]|$) ]]; then
    [[ "$event" == PostToolUse ]] || exit 0
    url=$(cd "$cwd" 2>/dev/null && gh pr view --json url,state --jq 'select(.state == "OPEN") | .url' 2>/dev/null)
    [[ -n "$url" ]] && arm "$url" "$session" "$cwd"
  fi
  exit 0
}

case "${1:-}" in
  "") hook_mode ;;
  start)
    parse_url "${2:-}" || { echo "usage: $0 start <pr-url>"; exit 1; }
    kill_watcher; reset_state
    echo "Watching $URL from round 0 (existing unresolved comments count as new)." ;;
  rearm)
    parse_url "${2:-}" || { echo "usage: $0 rearm <pr-url>"; exit 1; }
    [[ -d "$DIR" ]] || { echo "Not watched yet: use start"; exit 1; }
    rm -f "$DIR/stopped"
    echo "Re-arming $URL at round $(cat "$DIR/round")/$MAX_ROUNDS." ;;
  stop)
    parse_url "${2:-}" || { echo "usage: $0 stop <pr-url>"; exit 1; }
    touch "$DIR/stopped"; kill_watcher
    echo "Stopped $URL." ;;
  peek)
    parse_url "${2:-}" || { echo "usage: $0 peek <pr-url>"; exit 1; }
    [[ -f "$DIR/seen.json" ]] || { DIR=$(mktemp -d); echo '[]' > "$DIR/seen.json"; }   # unwatched PR: everything counts as new, nothing saved
    data=$(fetch) || exit 1
    echo "state=$(jq -r '.data.repository.pullRequest.state' <<<"$data") branch=$(jq -r '.data.repository.pullRequest.headRefName' <<<"$data") mergeable=$(jq -r '.data.repository.pullRequest.mergeable' <<<"$data") approvals=$(approvals <<<"$data") pending_checks=$(pending <<<"$data") failing_checks=$(failing <<<"$data")"
    new_items <<<"$data" | jq -r '.[] | if .kind == "check" then "- [check] \(.name): \(.conclusion) \(.url)" elif .kind == "conflict" then "- [conflict] conflicts with \(.base)" else "- [\(.kind), \(if .bot then "bot" else "HUMAN" end)] \(.author) \(.url)\n  \(.body | gsub("<[^>]*>"; " ") | gsub("&nbsp;"; " ") | gsub("\\s+"; " ") | .[0:200])" end' ;;
  status)
    for d in "$STATE_ROOT"/*/; do
      [[ -f "$d/round" ]] || continue
      pid=$(cat "$d/pid" 2>/dev/null); alive=no
      [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null && alive=yes
      echo "$(basename "$d") round=$(cat "$d/round") stopped=$([[ -f "$d/stopped" ]] && echo yes || echo no) running=$alive"
    done ;;
  prune)   # drop folders of PRs no longer open, or untouched for 14 days; skips running watchers
    for d in "$STATE_ROOT"/*/; do
      DIR="${d%/}"
      [[ -f "$DIR/round" ]] || continue
      pid=$(cat "$DIR/pid" 2>/dev/null)
      [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null && continue
      if [[ -z "$(find "$DIR" -type f -newermt '-14 days' 2>/dev/null)" ]]; then remove_state; continue; fi
      url=$(cat "$DIR/url" 2>/dev/null)
      if [[ -z "$url" ]]; then   # older folders: owner_repo_number (owners can't contain "_")
        name=$(basename "$DIR"); owner=${name%%_*}; rest=${name#*_}
        url="https://github.com/$owner/${rest%_*}/pull/${rest##*_}"
      fi
      state=$(gh pr view "$url" --json state --jq .state 2>/dev/null) || continue   # offline or no access: keep it
      [[ "$state" != OPEN ]] && remove_state
    done ;;
  kill-session)
    for d in "$STATE_ROOT"/*/; do
      [[ "$(cat "$d/session" 2>/dev/null)" == "${2:-}" ]] || continue
      DIR="${d%/}"; kill_watcher
    done ;;
  *) echo "usage: $0 [start|rearm|stop|peek <pr-url> | status | kill-session <id>]"; exit 1 ;;
esac
