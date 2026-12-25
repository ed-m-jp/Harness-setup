#!/usr/bin/env bash
# Read-only PR notifier. Exit 2 wakes the agent; the agent owns remediation.
# Atomic per-PR state; never signal an arbitrary process ID.
set -uo pipefail
umask 077

STATE_ROOT="${PR_WATCH_STATE_ROOT:-$HOME/.claude/state/pr-watch}"
INTERVAL="${PR_WATCH_INTERVAL:-120}"
QUIET="${PR_WATCH_QUIET:-1800}"
SETTLE="${PR_WATCH_SETTLE:-60}"
MAX_ROUNDS="${PR_WATCH_MAX_ROUNDS:-6}"
APPROVALS="${PR_WATCH_APPROVALS:-2}"
MAX_CI_WAIT="${PR_WATCH_MAX_CI_WAIT:-900}"
MAX_ARM="${PR_WATCH_MAX_ARM:-3600}"
SELF="${CLAUDE_PLUGIN_ROOT:-$HOME/.claude}/hooks/pr-watch.sh"
HANDLER=pr-watch-handler
[[ -z "${CLAUDE_PLUGIN_ROOT:-}" ]] || HANDLER=harness:pr-watch-handler

parse_url() {
  [[ "$1" =~ ^https://github\.com/([A-Za-z0-9-]+)/([A-Za-z0-9_.-]+)/pull/([1-9][0-9]*)/?$ ]] || return 1
  OWNER=${BASH_REMATCH[1],,}; REPO=${BASH_REMATCH[2],,}; NUM=${BASH_REMATCH[3]}
  [[ "$REPO" != . && "$REPO" != .. ]] || return 1
  URL="https://github.com/$OWNER/$REPO/pull/$NUM"
  DIR="$STATE_ROOT/${OWNER}_${REPO}_${NUM}"
}
open_lock() {
  mkdir -p "$STATE_ROOT/.locks" || return 1
  [[ ! -L "$STATE_ROOT" && ! -L "$STATE_ROOT/.locks" && ! -L "$DIR" ]] || return 1
  local lock="$STATE_ROOT/.locks/${OWNER}_${REPO}_${NUM}.lock"
  [[ ! -L "$lock" ]] || return 1
  exec {LOCK_FD}>"$lock"
}
lock_state() { flock -x -w 10 "$LOCK_FD"; }
unlock_state() { flock -u "$LOCK_FD"; }
close_lock() { exec {LOCK_FD}>&-; }
atomic_json() {
  local target=$1 value=$2 tmp
  [[ ! -L "$target" && ( ! -e "$target" || -f "$target" ) ]] || return 1
  tmp=$(mktemp "$(dirname -- "$target")/.write.XXXXXXXX") || return 1
  if printf '%s\n' "$value" >"$tmp" && mv -f -- "$tmp" "$target"; then return 0; fi
  rm -f -- "$tmp"; return 1
}
save_state() { atomic_json "$DIR/state.json" "$STATE"; }
empty_state() {
  jq -nc --arg url "$URL" '{version:1,url:$url,round:0,window_start:0,seen:[],stopped:false,watch:null}'
}
valid_state() {
  jq -e --arg url "$URL" '.version==1 and .url==$url and .pending==null and
    (.round|type=="number" and .>=0 and .==floor) and
    (if has("window_start") then (.window_start|type=="number" and .>=0 and .==floor) and .window_start<=.round else true end) and
    (.seen|type=="array" and all(.[];type=="string")) and (.stopped|type=="boolean") and
    (.watch==null or (.watch|type=="object" and (.token|type=="string") and (.session|type=="string")))' >/dev/null <<<"$STATE"
}
load_state() { # under lock; seen means notified, not resolved
  [[ ! -L "$DIR" && ! -L "$DIR/state.json" ]] || return 1
  if [[ -f "$DIR/state.json" ]]; then
    STATE=$(cat "$DIR/state.json") && valid_state
    return
  fi
  STATE=$(empty_state) || return 1
  if [[ -f "$DIR/round" && -f "$DIR/seen.json" ]]; then
    local pid round stopped=false probe
    pid=$(cat "$DIR/pid" 2>/dev/null || true)
    # Refuse migration for a live PID or an inconclusive probe. Signal 0 does not
    # deliver a signal; only ESRCH proves the old process no longer exists.
    if [[ "$pid" =~ ^[1-9][0-9]*$ ]]; then
      probe=$(python3 - "$pid" <<'PY'
import os
import sys
try:
    os.kill(int(sys.argv[1]), 0)
except ProcessLookupError:
    print("gone")
except (OSError, OverflowError, ValueError):
    sys.exit(2)
PY
      ) || return 1
      # A successful probe must explicitly confirm absence. Interpreter startup
      # errors (including exit 1) never authorize migration.
      [[ "$probe" == gone ]] || return 1
    fi
    round=$(cat "$DIR/round") || return 1
    [[ "$round" =~ ^(0|[1-9][0-9]*)$ ]] || return 1
    [[ -f "$DIR/stopped" ]] && stopped=true
    STATE=$(jq --argjson r "$round" --slurpfile seen "$DIR/seen.json" --argjson stopped "$stopped" \
      '.round=$r|.seen=$seen[0]|.stopped=$stopped' <<<"$STATE") || return 1
  elif [[ "${1:-0}" != 1 || -e "$DIR/round" || -e "$DIR/seen.json" ]]; then return 1; fi
  valid_state && mkdir -p "$DIR" && save_state
}
update_state() { STATE=$(jq -ce "$@" <<<"$STATE") && save_state; }
owns_watch() { jq -e --arg token "$TOKEN" '.watch.token==$token' >/dev/null <<<"$STATE"; }
lock_active() {
  lock_state || exit 1
  if ! load_state || ! owns_watch || [[ "$(jq -r '.stopped' <<<"$STATE")" == true ]]; then unlock_state; exit 0; fi
}
finish_watch() {
  if lock_state; then
    if [[ -f "$DIR/state.json" ]] && load_state && owns_watch; then update_state '.watch=null' || true; fi
    unlock_state
  fi
}
remove_state() {
  [[ "$DIR" == "$STATE_ROOT"/?* && -d "$DIR" && ! -L "$DIR" ]] || return 1
  rm -f -- "$DIR"/state.json "$DIR"/round-*.json "$DIR"/seen.json "$DIR"/round \
    "$DIR"/url "$DIR"/stopped "$DIR"/pid "$DIR"/session "$DIR"/cwd "$DIR"/.write.* && rmdir -- "$DIR"
}
viewer() {
  if [[ -n "${PR_WATCH_FIXTURES:-}" ]]; then cat "$STATE_ROOT/me"
  else timeout 25s gh api --hostname github.com user --jq .login
  fi
}
PAGE_INFO='pageInfo{hasNextPage hasPreviousPage endCursor}'
COMMENT_FIELDS='id body url author{login __typename}'
THREAD_FIELDS="id isResolved path line comments(first:100){$PAGE_INFO nodes{$COMMENT_FIELDS}}"
CHECK_FIELDS='__typename ... on CheckRun{databaseId name status conclusion detailsUrl checkSuite{app{slug}}} ... on StatusContext{context state targetUrl}'
REVIEW_FIELDS='state commit{oid} author{login __typename}'
fetch() {
  if [[ -n "${PR_WATCH_FIXTURES:-}" ]]; then   # tests: replay fake GitHub replies listed in this file, one per call, the last one repeats
    local n fx; n=$(cat "$STATE_ROOT/.calls" 2>/dev/null || echo 0); echo $((n + 1)) > "$STATE_ROOT/.calls"
    fx=$(sed -n "$((n + 1))p" "$PR_WATCH_FIXTURES"); [[ -n "$fx" ]] || fx=$(tail -n 1 "$PR_WATCH_FIXTURES")
    cat "$fx"; return
  fi
  timeout 25s gh api --hostname github.com graphql -F owner="$OWNER" -F repo="$REPO" -F num="$NUM" -f query="
query(\$owner:String!,\$repo:String!,\$num:Int!){repository(owner:\$owner,name:\$repo){pullRequest(number:\$num){
  id url number state headRefName headRefOid headRepository{nameWithOwner} baseRefName mergeable reviewDecision
  commits(last:1){nodes{commit{oid statusCheckRollup{id state contexts(first:100){$PAGE_INFO nodes{$CHECK_FIELDS}}}}}}
  latestReviews(first:100){$PAGE_INFO nodes{$REVIEW_FIELDS}}
  reviews(first:100){$PAGE_INFO nodes{state $COMMENT_FIELDS}}
  comments(first:100){$PAGE_INFO nodes{$COMMENT_FIELDS}}
  reviewThreads(first:100){$PAGE_INFO nodes{$THREAD_FIELDS}}
}}}"
}

valid_snapshot() {
  jq -e --arg url "$URL" --argjson num "$NUM" '
    def full: type=="object" and (.nodes|type=="array" and all(.[];type=="object"))
      and .pageInfo.hasNextPage==false and .pageInfo.hasPreviousPage==false;
    def comment: (.id|type=="string" and length>0) and (.body|type=="string");
    ((.errors // [])|type=="array" and length==0)
    and (.data.repository.pullRequest as $p |
      ($p.url|type=="string" and ascii_downcase==$url) and $p.number==$num
      and ($p.state|IN("OPEN","CLOSED","MERGED"))
      and (if $p.state!="OPEN" then true else
        ($p.headRefName|type=="string" and length>0)
        and ($p.headRepository.nameWithOwner|type=="string" and length>0)
        and ($p.headRefOid|type=="string" and test("^[a-f0-9]{40}$"))
        and ($p.baseRefName|type=="string" and length>0)
        and ($p.mergeable|IN("MERGEABLE","CONFLICTING","UNKNOWN"))
        and ($p.commits.nodes|type=="array" and length==1)
        and $p.commits.nodes[0].commit.oid==$p.headRefOid
        and ($p.commits.nodes[0].commit.statusCheckRollup |
          .==null or (.contexts|full and all(.nodes[];
            if .__typename=="CheckRun" then (.databaseId|type=="number") and (.name|type=="string") and (.status|type=="string")
            elif .__typename=="StatusContext" then (.context|type=="string") and (.state|type=="string")
            else false end)))
        and ($p.latestReviews|full and all(.nodes[];(.state|type=="string")))
        and ($p.reviews|full and all(.nodes[];comment))
        and ($p.comments|full and all(.nodes[];comment))
        and ($p.reviewThreads|full and all(.nodes[];(.id|type=="string") and (.isResolved|type=="boolean") and (.comments|full and all(.nodes[];comment))))
      end))' >/dev/null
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
    | length;
  def approvals: .data.repository.pullRequest as $p |
    [$p.latestReviews.nodes[] | select(.state=="APPROVED" and .commit.oid==$p.headRefOid
      and .author.__typename=="User" and (.author.login|type=="string") and .author.login!=$me)
    | .author.login] | unique | length;
  def green: (.data.repository.pullRequest.commits.nodes[0].commit.statusCheckRollup.state=="SUCCESS")
    and ([checks] | length>0 and all(.[]; if .__typename=="CheckRun" then .status=="COMPLETED"
      and (.conclusion|IN("SUCCESS","NEUTRAL","SKIPPED")) else .state=="SUCCESS" end));
  def no_changes_requested: .data.repository.pullRequest as $p |
    $p.reviewDecision!="CHANGES_REQUESTED" and
    (any($p.latestReviews.nodes[]; .state=="CHANGES_REQUESTED" and .author.__typename=="User")|not);'

# Evaluate the observed head once; both polling and preview use this result.
snapshot_summary() {
  jq --arg me "$VIEWER" --argjson seen "$(jq '.seen' <<<"$STATE")" "$CHECKS_JQ"'
    def who: (.author.login // "ghost");
    def bot: ((.author.__typename // "") == "Bot") or (who | endswith("[bot]"));
    def clean: gsub("<!--[\\s\\S]*?-->"; "");
    def unseen_items: $seen as $s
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
        | select(.id | IN($s[]) | not) ];
    {approvals:approvals,pending:pending_checks,failing:(failed_checks|length),
     green:green,clear_review:no_changes_requested,items:unseen_items,
     head:.data.repository.pullRequest.headRefOid,mergeable:.data.repository.pullRequest.mergeable}'
}


checkout_matches() {
  local data=$1 head expected expected_repo branch sha candidate target path="" field matches=0
  IFS=$'\t' read -r head expected expected_repo < <(jq -r '.data.repository.pullRequest|[.headRefName,.headRefOid,.headRepository.nameWithOwner]|@tsv' <<<"$data")
  branch=$(git -C "$WATCH_CWD" branch --show-current 2>/dev/null) || { echo "checkout unavailable"; return 1; }
  candidate=$WATCH_CWD
  if [[ "$branch" != "$head" ]]; then
    # Only linked worktrees of this repository; never switch branches.
    while IFS= read -r -d '' field; do
      case "$field" in
        'worktree '*) path=${field#worktree } ;;
        "branch refs/heads/$head") [[ -n "$path" ]] && { candidate=$path; matches=$((matches+1)); } ;;
        '') path="" ;;
      esac
    done < <(git -C "$WATCH_CWD" worktree list --porcelain -z 2>/dev/null)
    [[ "$matches" == 1 ]] || { echo "its branch $head isn't checked out uniquely in the linked worktrees of $WATCH_CWD"; return 1; }
  fi
  branch=$(git -C "$candidate" branch --show-current 2>/dev/null) || { echo "checkout unavailable"; return 1; }
  [[ "$branch" == "$head" ]] || { echo "checkout branch changed"; return 1; }
  sha=$(git -C "$candidate" rev-parse HEAD 2>/dev/null) || { echo "local HEAD unavailable"; return 1; }
  [[ "$sha" == "$expected" ]] || { echo "local HEAD differs from the observed PR head"; return 1; }
  # Verify the actual selected checkout, including branch-specific push remotes.
  # Do not acknowledge feedback until all three identity components match.
  target=$(push_target "git push" "$candidate" checkout) || { echo "checkout push repository unavailable or ambiguous"; return 1; }
  jq -e --arg branch "$head" --arg sha "$expected" --arg repo "$expected_repo" '
    .branch==$branch and .sha==$sha and .repo==($repo|ascii_downcase)' <<<"$target" >/dev/null ||
    { echo "checkout push repository or head differs from the observed PR head"; return 1; }
  WATCH_CWD=$candidate
}
deliver() {
  local data=$1 items=$2 appr=$3 round window_round items_file ncom nchk ncon
  if ! checkout_matches "$data" >&2; then
    # Delivery holds the verified owner's lock. Release it without acknowledging feedback.
    if update_state '.watch=null'; then
      unlock_state
      trap - EXIT
    else
      echo "PR review watch: cannot release polling ownership; inspect status before recovery." >&2
      unlock_state
    fi
    echo "PR review watch: $URL checkout mismatch. Don't fix anything or switch branches; ask Edward and rearm when correct." >&2
    exit 2
  fi
  round=$(( $(jq -r '.round' <<<"$STATE") + 1 ))
  window_round=$(( round - $(jq -r '.window_start // 0' <<<"$STATE") ))
  items_file="$DIR/round-$round.json"
  atomic_json "$items_file" "$items" &&
    update_state --argjson items "$items" '.round+=1|.seen=(.seen+[$items[].id]|unique)|.watch=null' || {
      echo "PR review watch: cannot record notification; inspect feedback and rearm." >&2; exit 2; }
  unlock_state; trap - EXIT
  read -r ncom nchk ncon < <(jq -r '[([.[]|select(.kind!="check" and .kind!="conflict")]|length),([.[]|select(.kind=="check")]|length),([.[]|select(.kind=="conflict")]|length)]|@tsv' <<<"$items")
  {
    echo "PR review watch: round $window_round/$MAX_ROUNDS (notification $round) on $URL ($appr approval(s)). $ncom new comment(s), $nchk failing check(s), $ncon merge conflict(s); full text in $items_file"
    printf 'Observed checkout: %q\n' "$WATCH_CWD"
    jq -c '.data.repository.pullRequest|{headRefName,headRefOid,headRepository:.headRepository.nameWithOwner,baseRefName}' <<<"$data"
    echo "Invoke /$HANDLER in this session with this PR, checkout, round and item file. Observed identity is not mutation authorization. If the skill is unavailable, report that and retain the round for recovery."
    jq -r '.[] | if .kind == "check" then "- [check] \(.name): \(.conclusion) \(.url)"
      elif .kind == "conflict" then "- [conflict] the PR branch conflicts with \(.base)"
      else "- [\(.kind), \(if .bot then "bot" else "HUMAN" end)] \(.author)\(if .path then " \(.path):\(.line // "?")" else "" end)\(if .thread then " thread=\(.thread)" else "" end) \(.url)\n  \(.body | gsub("<[^>]*>"; " ") | gsub("&nbsp;"; " ") | gsub("\\s+"; " ") | .[0:300])" end' <<<"$items"
    (( window_round >= MAX_ROUNDS )) && echo "This is the last round ($MAX_ROUNDS max): handle it, then stop and summarise for Edward what is left."
  } >&2
  exit 2
}

watch_loop() {
  local armed=$SECONDS quiet_from=$SECONDS data state summary appr pend fail head new green clear_review mergeable ncom fail_since="" ready=0 issue=""
  trap finish_watch EXIT
  VIEWER=$(viewer 2>/dev/null) && [[ "$VIEWER" =~ ^[A-Za-z0-9-]+$ ]] || { echo "PR review watch: cannot verify viewer identity; monitoring incomplete." >&2; exit 2; }
  while :; do
    lock_active; unlock_state
    if data=$(fetch 2>/dev/null) && valid_snapshot <<<"$data" 2>/dev/null; then
      lock_active
      state=$(jq -r '.data.repository.pullRequest.state' <<<"$data")
      if [[ "$state" != OPEN ]]; then remove_state || exit 1; unlock_state; trap - EXIT; exit 0; fi
      summary=$(snapshot_summary <<<"$data") || { echo "PR review watch: cannot evaluate snapshot; monitoring incomplete." >&2; exit 2; }
      read -r appr pend fail green clear_review head mergeable < <(jq -r '[.approvals,.pending,.failing,.green,.clear_review,.head,.mergeable]|@tsv' <<<"$summary")
      new=$(jq -c '.items' <<<"$summary") || exit 1
      issue=""
      (( pend > 0 )) && quiet_from=$SECONDS
      if (( appr >= APPROVALS && pend == 0 && fail == 0 )) && [[ "$new" == "[]" && "$mergeable" == MERGEABLE && "$green" == true && "$clear_review" == true ]]; then
        update_state '.stopped=true|.watch=null' || exit 1
        unlock_state; trap - EXIT
        echo "PR review watch: $URL has $appr current-head approvals and green CI, watcher stopped. Tell Edward; don't mark it ready or merge." >&2
        exit 2
      fi
      if [[ "$new" != "[]" ]]; then
        ncom=$(jq '[.[]|select(.kind!="check")]|length' <<<"$new")
        [[ -n "$fail_since" ]] || fail_since=$SECONDS
        if (( ncom > 0 || pend == 0 || SECONDS - fail_since >= MAX_CI_WAIT )); then
          if (( ready )); then deliver "$data" "$new" "$appr"; fi
          ready=1; unlock_state; sleep "$SETTLE"; continue
        fi
        ready=0
      else fail_since=""; ready=0; fi
      [[ "$green" == true ]] || issue="CI is not confirmed green"
      unlock_state
    else
      issue="GitHub lookup incomplete, malformed, failed or truncated"; ready=0
    fi
    if (( SECONDS - quiet_from >= QUIET || SECONDS - armed >= MAX_ARM )); then
      lock_active
      update_state '.watch=null' || exit 1
      unlock_state; trap - EXIT
      if [[ "$issue" == GitHub* ]]; then
        echo "PR review watch: $URL monitoring incomplete ($issue). Inspect the PR with GitHub tools, including pagination; rearm when appropriate." >&2
      else
        echo "PR review watch: nothing new on $URL within the watch window${issue:+ ($issue)}; watcher stopped. Rearm on next push or explicitly." >&2
      fi
      exit 2
    fi
    sleep "$INTERVAL"
  done
}

arm() {
  local mode=$4 wd
  parse_url "$1" || exit 0
  [[ -n "$2" ]] || exit 0
  wd=$(git -C "$3" rev-parse --show-toplevel 2>/dev/null) || { echo "PR review watch: checkout unavailable." >&2; exit 2; }
  open_lock && lock_state || exit 1
  if ! load_state "$([[ "$mode" == create ]] && echo 1 || echo 0)"; then
    unlock_state
    [[ "$mode" == push && ! -d "$DIR" ]] && exit 0
    echo "PR review watch: no usable state for $URL; inspect and start explicitly." >&2; exit 2
  fi
  jq -e --arg sid "$2" --arg mode "$mode" --argjson cap "$MAX_ROUNDS" '
    .stopped==false and (.round-(.window_start // 0))<$cap and
    (.watch==null or ($mode=="push" and .watch.session==$sid))
  ' >/dev/null <<<"$STATE" || { unlock_state; exit 0; }
  TOKEN=$(python3 -c 'import uuid; print(uuid.uuid4())') || exit 1
  WATCH_CWD=$wd
  update_state --arg token "$TOKEN" --arg sid "$2" '.watch={token:$token,session:$sid}' || exit 1
  unlock_state
  watch_loop
}
# Resolve literal single-branch pushes only. Never execute the hook's command text.
# Unknown commands leave monitoring to the existing explicit recovery path.
# Checkout mode resolves the configured push identity without inferring a refspec.
push_target() {
  python3 - "$1" "$2" "${3:-push}" <<'PY'
import json
import os
import re
import shlex
import subprocess
import sys

cmd, cwd, mode_kind = sys.argv[1:]
try:
    if any(c in cmd for c in ("$", chr(96), "\n", "\r", "\\", "#", "~", "*", "?", "[", "]", "{", "}")):
        raise ValueError("non-literal command")
    lexer = shlex.shlex(cmd, posix=True, punctuation_chars=True)
    lexer.whitespace_split = True
    args = list(lexer)
    if args[:1] == ["cd"] and len(args) >= 4 and args[2] == "&&":
        if args[1].startswith("-") or (not os.path.isabs(args[1]) and os.environ.get("CDPATH")):
            raise ValueError("ambiguous cd")
        cwd, args = os.path.join(cwd, args[1]), args[3:]
    if args[:2] == ["git", "-C"] and len(args) >= 4:
        cwd, args = os.path.join(cwd, args[2]), ["git"] + args[3:]
    if args[:2] != ["git", "push"] or any(a in (";", "&", "&&", "|", "||", "(", ")", "<", ">") for a in args[2:]):
        raise ValueError("not a simple push")
    args = args[2:]
    while args and args[0] in ("-u", "--set-upstream", "--porcelain"):
        args.pop(0)
    if len(args) > 2 or any(a.startswith("-") for a in args):
        raise ValueError("unsupported push")

    def git(*argv):
        return subprocess.check_output(["git", "-C", cwd, *argv], stderr=subprocess.DEVNULL, text=True, timeout=5).rstrip("\n")

    def config(key):
        try:
            return git("config", "--get-all", key)
        except subprocess.CalledProcessError as exc:
            if exc.returncode != 1:
                raise
            return ""

    cwd = git("rev-parse", "--show-toplevel")
    current = git("branch", "--show-current")
    remote = args[0] if args else ""
    if len(args) == 2:
        source, sep, dest = args[1].partition(":")
        branch = current if source == "HEAD" else source.removeprefix("refs/heads/")
        if not branch or (sep and dest not in (branch, "refs/heads/" + branch)):
            raise ValueError("different destination or deletion")
        if not sep and config("remote." + remote + ".push"):
            raise ValueError("configured destination mapping")
    else:
        branch = current
        if not branch:
            raise ValueError("detached checkout")
        upstream = config("branch." + branch + ".remote")
        remote = remote or config("branch." + branch + ".pushRemote") or config("remote.pushDefault") or upstream
        if not remote:
            remotes = git("remote").splitlines()
            remote = "origin" if "origin" in remotes else remotes[0] if len(remotes) == 1 else ""
        if mode_kind == "push":
            mode = config("push.default") or "simple"
            merge = config("branch." + branch + ".merge")
            if mode not in ("simple", "current", "upstream") or config("remote." + remote + ".push"):
                raise ValueError("ambiguous default refspec")
            if mode == "upstream" and (remote != upstream or merge != "refs/heads/" + branch):
                raise ValueError("different upstream")
            if mode == "simple" and remote == upstream and merge and merge != "refs/heads/" + branch:
                raise ValueError("different upstream")
    if not remote or remote.startswith("-") or "\n" in remote or not branch:
        raise ValueError("unsupported remote or branch")
    if config("remote." + remote + ".mirror").lower() not in ("", "false", "no", "off", "0"):
        raise ValueError("mirror push")
    git("check-ref-format", "refs/heads/" + branch)
    sha = git("rev-parse", "--verify", "HEAD" if mode_kind == "checkout" else "refs/heads/" + branch)
    urls = git("remote", "get-url", "--push", "--all", remote).splitlines()
    if len(urls) != 1:
        raise ValueError("ambiguous remote")
    match = re.fullmatch(r"(?:https://github\.com/|ssh://git@github\.com/|git@github\.com:)([A-Za-z0-9-]+)/([A-Za-z0-9_.-]+?)(?:\.git)?/?", urls[0])
    if not match or match[2] in (".", ".."):
        raise ValueError("unsupported push URL")
    print(json.dumps({"cwd": cwd, "branch": branch, "sha": sha, "repo": (match[1] + "/" + match[2]).lower()}))
except (ValueError, OSError, subprocess.SubprocessError):
    sys.exit(1)
PY
}
hook_mode() {
  local input cmd event session cwd url output target branch sha repo candidates
  # Accept paired single/double quotes around a literal URL, without evaluating shell text.
  local rearm_re='pr-watch\.sh["'"'"']?[[:space:]]+(start|rearm|restart|start-if-idle|rearm-if-idle)[[:space:]]+(["'"'"']?)(https://github\.com/[A-Za-z0-9-]+/[A-Za-z0-9_.-]+/pull/[1-9][0-9]*/?)(["'"'"']?)([[:space:]]|$)'
  input=$(cat)
  cmd=$(jq -r '.tool_input.command // ""' <<<"$input")
  event=$(jq -r '.hook_event_name // ""' <<<"$input")
  session=$(jq -r '.session_id // ""' <<<"$input")
  cwd=$(jq -r '.cwd // "."' <<<"$input")
  if [[ "$cmd" =~ (^|[[:space:]])gh[[:space:]]+pr[[:space:]]+create([[:space:]]|$) ]]; then
    case "$event" in
      PostToolUse) output=$(jq -r '.tool_response|if type=="string" then . else (.stdout // "") end' <<<"$input") ;;
      PostToolUseFailure) output=$(jq -r '.error // ""' <<<"$input") ;;
      *) exit 0 ;;
    esac
    url=$(grep -oE 'https://github\.com/[A-Za-z0-9-]+/[A-Za-z0-9_.-]+/pull/[1-9][0-9]*' <<<"$output" | sort -u)
    if ! parse_url "$url"; then
      echo "PR review watch: creation returned no unique PR URL. Inspect the actual draft and start explicitly; do not guess its identity." >&2; exit 2
    fi
    if [[ "$event" == PostToolUseFailure ]]; then
      echo "PR review watch: creation partially failed; inspect $URL and start monitoring explicitly after verifying identity and checkout." >&2; exit 2
    fi
    arm "$URL" "$session" "$cwd" create
  elif [[ "$cmd" =~ $rearm_re ]]; then
    [[ "$event" == PostToolUse && "${BASH_REMATCH[2]}" == "${BASH_REMATCH[4]}" ]] && arm "${BASH_REMATCH[3]}" "$session" "$cwd" explicit
  elif [[ "$cmd" == *git* && "$cmd" =~ [[:space:]]push([[:space:]]|$) ]]; then
    [[ "$event" == PostToolUse ]] || exit 0
    target=$(push_target "$cmd" "$cwd") || exit 0
    cwd=$(jq -r '.cwd' <<<"$target")
    branch=$(jq -r '.branch' <<<"$target")
    sha=$(jq -r '.sha' <<<"$target")
    repo=$(jq -r '.repo' <<<"$target")
    candidates=$(cd "$cwd" && GH_HOST=github.com timeout 25s gh pr list --head "$branch" --state open --limit 100 --json url,state,headRefName,headRefOid,headRepository,headRepositoryOwner 2>/dev/null) || exit 0
    # Match the pushed head repository, branch and SHA, not the session's PR.
    url=$(jq -er --arg branch "$branch" --arg sha "$sha" --arg repo "$repo" '
      select(type=="array" and length<100) |
      [.[] | select(.state=="OPEN" and .headRefName==$branch and
        ((.headRepositoryOwner.login+"/"+.headRepository.name)|ascii_downcase)==$repo)] |
      select(length==1 and .[0].headRefOid==$sha) | .[0].url' <<<"$candidates" 2>/dev/null) || exit 0
    [[ -n "$url" ]] && arm "$url" "$session" "$cwd" push
  fi
  exit 0
}
case "${1:-}" in
  "") hook_mode ;;
  start|rearm|restart|stop|start-if-idle|rearm-if-idle)
    parse_url "${2:-}" || { echo "Invalid GitHub PR URL" >&2; exit 1; }
    open_lock && lock_state && load_state "$([[ "$1" == start || "$1" == start-if-idle ]] && echo 1 || echo 0)" || exit 1
    if [[ "$1" == start-if-idle || "$1" == rearm-if-idle ]]; then
      # Automatic recovery never clears an owner or reverses a stop.
      # The PostToolUse hook rechecks the same eligibility before claiming.
      if ! jq -e --argjson cap "$MAX_ROUNDS" '.watch==null and .stopped==false and (.round-(.window_start // 0))<$cap' >/dev/null <<<"$STATE"; then
        echo "PR review watch: conditional recovery refused for $URL; check status." >&2; exit 1
      fi
    elif [[ "$1" == stop ]]; then
      update_state '.stopped=true|.watch=null' || exit 1
    elif [[ "$1" == restart ]]; then
      if ! jq -e --argjson cap "$MAX_ROUNDS" '(.round-(.window_start // 0)) >= $cap and .watch==null' >/dev/null <<<"$STATE"; then
        echo "PR review watch: restart requires an exhausted, unarmed window." >&2; exit 1
      fi
      update_state '.window_start=.round|.stopped=false|.watch=null' || exit 1
    else
      if ! jq -e --argjson cap "$MAX_ROUNDS" '(.round-(.window_start // 0)) < $cap' >/dev/null <<<"$STATE"; then
        echo "PR review watch: $URL window exhausted; only an explicit user-directed restart opens a fresh window." >&2; exit 1
      fi
      update_state '.stopped=false|.watch=null' || exit 1
    fi
    unlock_state
    echo "$1 $URL (window $(jq -r '.round-(.window_start // 0)' <<<"$STATE")/$MAX_ROUNDS; notification history retained; use status to check recorded ownership)." ;;
  peek)
    parse_url "${2:-}" || exit 1
    if [[ -f "$DIR/state.json" ]]; then STATE=$(cat "$DIR/state.json") && valid_state || exit 1
    elif [[ -f "$DIR/seen.json" ]]; then STATE=$(empty_state | jq --slurpfile seen "$DIR/seen.json" '.seen=$seen[0]') || exit 1
    else STATE=$(empty_state); fi
    [[ "${3:-}" != --all ]] || STATE=$(jq '.seen=[]' <<<"$STATE")
    VIEWER=$(viewer 2>/dev/null) || exit 1
    data=$(fetch) && valid_snapshot <<<"$data" 2>/dev/null || { echo "Incomplete GitHub snapshot; inspect with GitHub tools." >&2; exit 1; }
    state=$(jq -r '.data.repository.pullRequest.state' <<<"$data"); echo "state=$state"
    [[ "$state" != OPEN ]] || snapshot_summary <<<"$data" ;;
  status|prune|kill-session)
    action=$1
    [[ "$action" != kill-session || -n "${2:-}" ]] || exit 1
    for d in "$STATE_ROOT"/*/; do
      [[ -f "$d/state.json" || -f "$d/round" ]] || continue
      name=$(basename "$d"); owner=${name%%_*}; rest=${name#*_}
      parse_url "https://github.com/$owner/${rest%_*}/pull/${rest##*_}" || continue
      open_lock || continue
      if ! flock -x -w 1 "$LOCK_FD"; then echo "PR review watch: busy state; $action skipped for $URL." >&2; close_lock; continue; fi
      if load_state; then
        case "$action" in
          status) jq -r --argjson cap "$MAX_ROUNDS" '"\(.url) round=\(.round) window=\(.round-(.window_start // 0))/\($cap) exhausted=\((.round-(.window_start // 0)) >= $cap) stopped=\(.stopped) armed=\(.watch!=null)"' <<<"$STATE" ;;
          kill-session)
            if jq -e --arg sid "$2" '.watch.session==$sid' >/dev/null <<<"$STATE"; then update_state '.watch=null' || exit 1; fi ;;
          prune)
            if [[ "$(jq '.watch==null' <<<"$STATE")" == true ]]; then
              before=$STATE; unlock_state
              observed=$(timeout 25s gh pr view "$URL" --repo "github.com/$OWNER/$REPO" --json state --jq .state 2>/dev/null) || observed=""
              lock_state || { close_lock; continue; }
              if [[ "$observed" == CLOSED || "$observed" == MERGED ]] && load_state && [[ "$STATE" == "$before" ]]; then remove_state || true; fi
            fi ;;
        esac
      fi
      unlock_state; close_lock
    done ;;
  *) echo "usage: $0 [start|rearm|restart|stop|start-if-idle|rearm-if-idle|peek <pr-url> | status | kill-session <id> | prune]" >&2; exit 1 ;;
esac
