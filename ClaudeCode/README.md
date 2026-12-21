# Claude Code setup

See the [skill catalogue](skills/README.md) for all active skills, their responsibilities and when to invoke them. This guide covers installation and operational setup. For an existing installation, start with the [read-only installation check and migration guide](MIGRATION.md) before replacing any files.

## Install the PR review watcher

The watcher follows a pull request after it opens and wakes Claude Code when new review comments, failing CI checks, or merge conflicts need attention.

### 1. Check prerequisites and copy the scripts

Run the commands from this `ClaudeCode/` directory in Linux or WSL. Check that all three scripts are present in [hooks/](hooks/) and that the tools are available.

```bash
gh auth status
jq --version
git --version
command -v setsid
command -v flock
command -v timeout
```

Stop if a script or tool is missing, or if GitHub authentication fails. Use `gh auth login` to sign in and your package manager to install missing tools. On Debian, `sudo apt install jq` installs jq.

Ask what name the watcher should use. The hook and handler address Edward by default. For a different name, adjust both installed files. Install the handler alongside the existing hook; it is loaded only for actionable feedback or explicit recovery.

```bash
mkdir -p ~/.claude/hooks
cp hooks/pr-watch.sh hooks/pr-watch-session-end.sh hooks/pr-watch-test.sh ~/.claude/hooks/
mkdir -p ~/.claude/skills/pr-watch-handler
cp skills/pr-watch-handler/SKILL.md ~/.claude/skills/pr-watch-handler/
test -s ~/.claude/skills/pr-watch-handler/SKILL.md
bash -n ~/.claude/hooks/pr-watch.sh &&
  bash -n ~/.claude/hooks/pr-watch-session-end.sh &&
  bash -n ~/.claude/hooks/pr-watch-test.sh
```

### 2. Register the three watcher hooks

Run this merge from `ClaudeCode/`. It keeps existing settings and hooks, creates a backup when settings already exist, and uses the watcher registrations from this repo's [settings.json](settings.json). Re-running it updates the matching registrations in place.

```bash
(
  set -e
  settings="$HOME/.claude/settings.json"
  next=$(mktemp "$HOME/.claude/settings.json.pr-watch.XXXXXX")
  trap 'rm -f -- "$next"' EXIT
  input="$settings"
  if [ -f "$settings" ]; then
    backup=$(mktemp "$HOME/.claude/settings.json.bak-prwatch.XXXXXX")
    cp -p "$settings" "$backup"
    printf 'Settings backup: %s\n' "$backup"
  else
    input=/dev/null
  fi

  jq -n --slurpfile current "$input" --slurpfile repo settings.json '
    def watcher:
      .command == "bash \"$HOME/.claude/hooks/pr-watch.sh\"" or
      .command == "bash \"$HOME/.claude/hooks/pr-watch-session-end.sh\"";

    def merge_hook($event; $matcher; $hook):
      .hooks[$event] //= []
      | (.hooks[$event] | map(.matcher // "") | index($matcher)) as $group
      | if $group == null then
          .hooks[$event] += [
            {hooks: [$hook]} + (if $matcher == "" then {} else {matcher: $matcher} end)
          ]
        else
          .hooks[$event][$group].hooks |=
            if any(.[]; .command == $hook.command) then
              map(if .command == $hook.command then . + $hook else . end)
            else . + [$hook] end
        end;

    reduce (
      $repo[0].hooks | to_entries[] | .key as $event
      | .value[] | (.matcher // "") as $matcher
      | .hooks[] | select(watcher) | {event: $event, matcher: $matcher, hook: .}
    ) as $entry (($current[0] // {}); merge_hook($entry.event; $entry.matcher; $entry.hook))
  ' > "$next"

  jq -e '
    def registered($event; $matcher; $script; $timeout; $rewake):
      any(.hooks[$event][]? | select((.matcher // "") == $matcher) | .hooks[]?;
        .type == "command" and
        .command == ("bash \"$HOME/.claude/hooks/" + $script + "\"") and
        .timeout == $timeout and (.asyncRewake // false) == $rewake);

    registered("PostToolUse"; "Bash"; "pr-watch.sh"; 3900; true) and
    registered("PostToolUseFailure"; "Bash"; "pr-watch.sh"; 3900; true) and
    registered("SessionEnd"; ""; "pr-watch-session-end.sh"; 10; false)
  ' "$next" &&
    mv -- "$next" "$settings"
)
```

If either jq check fails, report the error and stop. The existing settings file is still in place.

### 3. Run the watcher tests

```bash
bash ~/.claude/hooks/pr-watch-test.sh
```

Expect a successful exit and a summary ending in `0 failed`. The suite uses a temporary Git repository and fake GitHub responses. If it reports a failure, share the `FAIL` lines and stop.

### 4. Confirm permission to push

Ask whether the receiving agent may commit and push review fixes and merge the base branch into the PR branch to resolve conflicts without asking each time. Record approval in the user's `CLAUDE.md` or memory. If approval is absent, the handler reports findings and asks before committing or pushing. Draft replies to human review threads for the user. Leave marking the PR ready and merging the PR to the user.

### 5. Reload and use the watcher

Restart Claude Code or open `/hooks` to load the registrations. A PR opened through `gh pr create` attempts automatic monitoring. For authorized monitoring, create-pr checks recorded ownership for the verified PR after creation or push; a quiet hook or successful push does not prove registration. An implicit push-time lookup failure stays quiet for unrelated pushes. Check the known PR's status and use the documented scoped recovery procedure only when eligible and authorized; report unconfirmed monitoring without restarting stopped or exhausted windows. For an existing PR without a prior watch, start watching only when asked.

| Command | Behavior |
| --- | --- |
| `bash ~/.claude/hooks/pr-watch.sh start <pr-url>` | Operator-directed start (may clear previous ownership or stopped state) |
| `bash ~/.claude/hooks/pr-watch.sh rearm <pr-url>` | Operator-directed recovery of stale ownership or stopped state within an eligible window |
| `bash ~/.claude/hooks/pr-watch.sh start-if-idle <pr-url>` | Conditional start for an authorized new watch; preserves existing ownership/stops |
| `bash ~/.claude/hooks/pr-watch.sh rearm-if-idle <pr-url>` | Conditional recovery of an existing unarmed, unstopped, unexhausted watch |
| `bash ~/.claude/hooks/pr-watch.sh restart <pr-url>` | Explicit user-directed restart of an exhausted window; preserves prior round files and notification history |
| `bash ~/.claude/hooks/pr-watch.sh status` | List recorded ownership, remaining window state and exhaustion |
| `bash ~/.claude/hooks/pr-watch.sh peek <pr-url> [--all]` | Preview new or all current feedback |
| `bash ~/.claude/hooks/pr-watch.sh stop <pr-url>` | Stop watching a PR |
| `bash ~/.claude/hooks/pr-watch.sh prune` | Clear state for confirmed merged or closed PRs |

## Sync a working tree to a dev box

[`devsync`](bin/devsync) runs a one-shot rsync from your Git working tree and exits. It sends current files in scope, including unignored new files and any explicitly selected builds. It skips Git metadata, common secret files, dependency folders, the installation-local `/.claude/qa-browser.local.json` policy, and paths covered by `PROTECT`. The local browser policy is excluded from transfer and protected from deletion even when unignored or tracked. Git-ignored files on the destination are protected from deletion. Remote-only files in scope can be deleted, so review the full dry run before syncing.

### Requirements and install

Use Linux or WSL with the checkout on the Linux filesystem. Install rsync on both machines (`sudo apt install rsync` on Debian). The local command also uses Git, Bash, SSH, and `flock`. Verify key-based SSH access before testing the sync, for example with `ssh -o BatchMode=yes -p 22 -i ~/.ssh/dev-box user@dev-box.example`.

From `ClaudeCode/`:

```bash
mkdir -p ~/.local/bin
install -m 755 bin/devsync ~/.local/bin/devsync
export PATH="$HOME/.local/bin:$PATH"
```

Put the PATH export in your shell startup file for future terminals.

[`bin/.gitattributes`](bin/.gitattributes) keeps `devsync` on LF line endings, including in Windows checkouts, so Bash can run it in WSL and Linux.

Put your SSH settings in a local `~/.config/devsync/defaults.conf`:

```bash
HOST=user@dev-box.example
PORT=22
KEY="$HOME/.ssh/dev-box"
```

`KEY` is optional when SSH can use its default keys or an agent. Values in the repo config override these defaults. `DEVBOX_HOST`, `DEVBOX_PORT`, and `DEVBOX_KEY` in your environment take precedence over both files.

### Per-repo config

Create `~/.config/devsync/<repo>.conf` locally. The name comes from the Git `origin` URL, or from the root directory if there is no origin. Set `DEVSYNC_CONF_DIR` to choose a different config directory. Otherwise it uses `$XDG_CONFIG_HOME/devsync` when set. The script sources these files as Bash. Use configs you control. A dry run can use the default destination without a repo config, and a real sync requires the repo config file.

```bash
# ~/.config/devsync/my-app.conf
DEST=code/my-app
```

| Setting | Default and use |
| --- | --- |
| `HOST`, `PORT`, `KEY` | Override the SSH settings from `defaults.conf` for this repo |
| `DEST` | `code/<repo>`, relative to the remote SSH user's home |
| `SCOPE` | Top-level paths in the current commit. Set an explicit array to limit transfers and deletions |
| `PROTECT` | Empty. Use an array of rsync exclude patterns for box-owned paths |
| `BUILD_ROOT` | Empty. Set to a directory such as `public/build` to select builds by name |
| `BUILD_ALIASES` | Empty. Use entries such as `ssr=bootstrap/ssr` to map a name to another directory |
| `FRONTEND` | Empty. Set a Bash regex such as `'^resources/(js\|css)/'` to require a build when matching files change |
| `NPM_DIRS` | `(.)`. List project-relative folders whose package manifest or lockfile changes should trigger `npm install` |

For example, a repo config with frontend builds might use:

```bash
DEST=code/my-app
SCOPE=(app config routes resources composer.json composer.lock)
PROTECT=(/storage/ /bootstrap/cache/)
BUILD_ROOT=public/build
BUILD_ALIASES=(ssr=bootstrap/ssr)
FRONTEND='^resources/(js|css)/'
NPM_DIRS=(. webpack)
# Include build commands and bundle mappings in comments for the Claude skill.
```

### Preview and run

```bash
devsync -n               # preview all sends (+) and deletions (-)
devsync                  # sync the tracked working tree
devsync -n admin ssr     # preview the same sync with two locally built folders
devsync admin ssr        # sync and upload those builds
devsync --no-build       # explicitly allow changed frontend sources without a build
```

Before the first sync, review every deletion and back up any remote-only work. Disable other uploaders targeting the same checkout. Expect a larger first transfer if the box copy came from a Windows checkout.

The script runs `composer install` when `composer.lock` changes and `npm install` in configured directories when their package files change. It lists newly synced files in `database/migrations/` for you to review and leaves migrations for you to run. Rsync exit 23 or 24 means some files failed to transfer or vanished during the run; devsync returns that nonzero status immediately, without dependency installation or migration reporting. Block affected QA. Review the reported paths. If permissions caused the errors, correct the ownership of the affected paths in the dev checkout, then preview and retry.

After a failed or interrupted transfer or dependency install, preserve the printed install plan. Already transferred manifests may disappear from the next preview even though installation did not run. For the same approved target and scope, verify the intended manifests and reconcile unconfirmed installs using `--reconcile-dependencies TARGET` in both the reviewed dry run and the actual retry, retaining any original build options. Devsync currently supports the existing root Composer and configured npm integrations; for example, if both root installs are pending:

```bash
devsync -n --reconcile-dependencies composer --reconcile-dependencies npm:.
devsync --reconcile-dependencies composer --reconcile-dependencies npm:.
```

Use only the required targets. Repeat the flag for each pending configured npm directory (`npm:DIR`, `.` for root). Unknown targets are rejected; there is no arbitrary remote command or new dependency-manager framework. A successful deployment requires the transfer and all required installs to complete. Recovery is explicit: callers must carry forward pending installs; there is no persistent tracker. If the previous plan is unavailable, resolve the uncertainty before QA. For other stacks, use the project's authorized dependency reconciliation procedure.

For Claude Code, copy [`skills/devsync/SKILL.md`](skills/devsync/SKILL.md) into `~/.claude/skills/devsync/`. Then use `/devsync` to run the dry-run and sync workflow.

## Other files in this setup

- [CLAUDE.md](CLAUDE.md) imports [MEMORY.md](MEMORY.md). Place both in `~/.claude/` with the `memory/` directory so the index links resolve.
- For the global context update, merge the revised policy and memory index/notes into your installed files; preserve local-only memories, user-specific permissions and project memory. Install [context-audit](skills/context-audit/SKILL.md) with the other personal skills. It supports repository-only inspection when `/context` or the work machine is unavailable. Static source size is not live token usage; compare actual context on the installed setup before claiming runtime gains. Audits are read-only; no settings changes are automatic.
- For behavioral harness improvement, install the complete [harness-audit](skills/harness-audit/SKILL.md) directory including its Grimoire. Invoke `/harness-audit reflect`, `history` or `compare` explicitly; no automatic scans or changes. See the [evaluation usage guide](../evaluation/USAGE.md) for the local metrics collector, data scope and independent A/B procedure. Keep evaluation files outside evaluated-agent context.
- `agents/` and `skills/` hold reusable agents and skills. For projects using the QA browser hooks, copy the QA entries from [projectSetting/settings.json](projectSetting/settings.json), retain the project's own `.claude/hook-rules/qa-browser.md` guidance, and configure its local origin policy as described below. The repository's [qa-browser.md](hook-rules/qa-browser.md) is a project-specific example, not universal guidance.
- To enable the branch and PR guard, copy `guard-branch-pr-create.sh` and the `create-pr` skill, then merge its `PreToolUse` registration from [settings.json](settings.json). The guard expects `/create-pr` when creating branches or PRs.
- For automatic review requests, keep the same `PR_DEFAULT_REVIEWERS_OWNER` and `PR_DEFAULT_REVIEWERS` environment settings. Reviewer selection now happens in create-pr before delivery; explicit reviewers override defaults. See scoped delivery migration below.

## Project-specific code review guidance

The global reviewers are language-neutral. Install [generate-review-guidance](skills/generate-review-guidance/SKILL.md) with the other personal skills and run `/generate-review-guidance` from a repository to generate or refresh its own review knowledge. It uses the native project auto-memory folder (see [Claude Code memory](https://code.claude.com/docs/en/memory#storage-location)), not a tracked project file. If the session cannot identify the location, use `/memory` to confirm it.

Only the index link loads with project memory at startup; the review skills read applicable guidance on demand. No profile is required for ordinary reviews. Guidance is contextual, not authorization. No automatic generation, hooks or settings changes.

Before switching an existing project to the new reviewers, generate its guidance and compare coverage against any previously curated project checklists. Preserve distinctive domain knowledge that is not obvious from source alone. Re-run the skill after material architecture or convention changes, not after every commit. The guide is local to the repository's memory on this installation; it is not automatically shared with other machines.

## Unified code review

Install `pull-request-review/` with its `grimoire/` and `references/` directories and the updated review agents. The old `pr-review-panel` skill is retired; remove its obsolete installed copy (including old references) using your usual safe installation process, and restart Claude Code if needed. Update any external callers to the canonical skill; the Light-task-runner already uses its name.

- `/pull-request-review local` — scoped local changes (fresh independent reviewer for self-authored/post-implementation changes).
- `/pull-request-review local staged-only` — index-only review.
- `/pull-request-review 123` — explicitly requested PR.
- `/pull-request-review 123 --comment` (also with `full-panel`) — draft short review comments after the report; publish only the exact comments and locations approved by the user.
- `/pull-request-review full-panel local` or `/pull-request-review full-panel 123` — all five specialists; adversary conditional on findings.

`grimoire/` is our convention for on-demand procedures, not a Claude Code feature or another skill. The main skill reads the required procedure only when needed. Keep the shared finding format beside the canonical skill. No wrapper, automatic PR discovery or model change.

## Behaviour-driven QA

Install `qa-planner/` with its `grimoire/` and `references/` directories, the updated `testing` and `create-pr` skills, Light runner, QA memory and both `qa-agent` and `qa-agent-non-browser` definitions. Restart Claude Code if needed. QA batches require fresh independent subagents; use existing authorized devsync for required builds/syncs. QA stays mandatory. Select checks by affected behaviour and consumers; browser regressions remain required for backend changes affecting user-facing flows. Browser QA remains headed and sequential. The planner's evidence contract allows actual non-visual verification without decorative screenshots. Install the updated `playwright-cli/` skill including `grimoire/` and `references/`. Browser batches use unique named sessions, reuse authentication within compatible batches, and collect meaningful evidence with systematic console/network checks. Check installed CLI compatibility when needed; no routine version/help preflight or automatic upgrades during QA. Routine browser batches use the agent's own instructions; read extra command references only for unfamiliar or version-dependent operations. The managed browser lifecycle below replaces the old shared directory purge. Keep sequential QA and do not assume backend isolation from browser output isolation.

## Managed browser QA lifecycle (Linux/WSL)

Prerequisites: Python 3.9+, Claude Code v2.1.295+ (required for PreToolUse `onFailure: block`) with agent/session and tool-use identity in hook payloads, and an installed Playwright CLI supporting `open --config`, JSON config `outputDir` and `list --json` with a `browsers` array of named open/closed sessions. No automatic upgrades. The hook uses the Python standard library, a private cache and short file locking; it is not a browser/OS sandbox.

1. Stop existing QA agents and verify no browser run is using the old shared cleanup hook. Back up project `.claude/settings.json` and keep unrelated settings/hooks. Install the two Python files from `hooks/` into `~/.claude/hooks/` (create that directory if needed), the updated QA skills/agent, and preserve or supply approved project-local guidance in `.claude/hook-rules/qa-browser.md`. Before starting managed QA, create `.claude/qa-browser.local.json` as described below; no legacy hardcoded-host fallback. Run `python3 ~/.claude/hooks/qa-browser-lifecycle-test.py` (fixture regression suite). The fixtures use temporary directories and a fake CLI, not your dev environment.
2. Merge only the browser hook registrations in `projectSetting/settings.json`: replace the prior browser guidance registrations and QA SubagentStart/Stop hooks; add the Bash PostToolUse, PostToolUseFailure and PermissionDenied registrations without removing unrelated hooks. In particular, REMOVE the old SubagentStop command that recursively deletes the entire `.playwright-cli` directory. Keep existing permissions. Reload Claude Code and inspect /hooks. Do not start QA with both old and new cleanup hooks active.
3. Before relying on the new lifecycle, verify installed CLI compatibility and actual hook payloads with an approved headed smoke batch at the project root. Check that the startup context assigns a namespace/config, direct open/goto/screenshot/close work, automatically named files land in the private output directory, PostToolUse and PostToolUseFailure settle the correct tool ID, and SubagentStop removes only its cache directory. Check a missing/crashing guard blocks the browser call, teardown errors do not restart the agent, and matching auto-mode denial events release only the denied tool ID. Test an explicit deny rule and parallel calls in one turn; missing completion/denial events must retain state. Confirm a separate manual session and its files, plus .qa-evidence, remain untouched. Verify baseline/optional CLI flags and run the 6b token/time comparison. Unsupported/ambiguous JSON listing blocks managed launch; report it rather than opening without ownership checks. If the CLI ignores the config's outputDir or an environment/global config overrides it, shared files remain untouched; fix configuration before claiming isolated cleanup or allowing concurrent browser activity.

Managed QA owns one cache directory per project/session/agent under `~/.cache/harness-browser-qa/`, with a random session namespace, config, output and small state record (no command arguments or credentials). The startup hook injects project guidance once. PreToolUse checks literal foreground commands, assigned session/engine/config, headed open, explicit approved target/auth navigation and unique evidence paths. Post hooks record completion; a matching PermissionDenied event releases only an explicitly denied call. PreToolUse fails closed, including hook crashes/timeouts through onFailure. Other hook errors report incomplete/deferred cleanup and allow completion. Stop removes only that private directory after known close and a fresh session-list check. Manual browser commands retain existing project guidance and their own files. Direct navigation outside the approved origin policy is blocked in managed QA. This guard does not classify deployments, enforce DNS/network isolation, inspect arbitrary eval/run-code or prevent browser-driven redirects/subrequests; approvals, approved destinations and agent rules still apply. Stop on an unapproved destination before further interaction.

### Project-local browser policy

The operator supplies a trusted, locally ignored `.claude/qa-browser.local.json` in each managed project's root. Keep it outside PR delivery and other deployment tooling; devsync explicitly excludes it from transfer and deletion. Start from [qa-browser.example.json](projectSetting/qa-browser.example.json); its reserved example origins are not real targets. Replace them with verified non-production origins, authorized authentication origins and known production hosts, after reviewing the actual project environment. Preserve any existing project-specific login guidance and permissions. Do not let the QA agent edit this policy or copy another project's authorization.

- `target_origins`: nonempty list of exact approved non-production origins. `auth_origins`: explicit list of additional login origins (empty if none). Both require HTTPS, or HTTP on literal localhost/127.0.0.1 for local testing; explicitly specify nondefault ports. No wildcards, implicit subdomains, credentials, paths beyond a root slash, queries or fragments. ASCII DNS hosts and IPv4 loopback only; IPv6 literals and other numeric host forms are unsupported.
- `production_hosts`: explicit list of known production DNS hosts (empty only when the operator confirms none apply); a listed host and all its subdomains are excluded regardless of scheme/port. A target/auth overlap with production or with each other invalidates the policy. No hostname convention can determine whether an origin actually serves production; the operator must verify classification. The policy is a maximum navigation allowlist, not authority for actions or shared writes.
- Missing, malformed, symlinked or conflicting policy fails closed for managed QA. The validated policy is pinned when the batch starts; a material change blocks non-cleanup operations until a fresh approved batch. Owned close and teardown still work after policy removal or change. Manual browser guidance remains unchanged. Do not switch to unmanaged execution to bypass this guard.

The global guard and agent contain no project host defaults. Explicitly enumerate any existing dev/staging and SSO origins during migration; do not broaden to all subdomains without individual review. Persistent/personal profiles remain outside managed QA; if isolated headed authentication is unavailable, report BLOCKED rather than attaching or sharing credentials. Validate the approved target, denied production/unknown targets, authentication and scoped cleanup in the installed smoke test.

On interruption, lost tool events (including explicit permission-rule or manual denials without a matching event), failed close, incompatible CLI output or cleanup failure, retain the private directory and report the blocker. Do not kill processes by name, delete shared .playwright-cli, or auto-prune ambiguous state. For recovery, inspect only the reported cache directory's state.json, confirm the owning agent has stopped and no tool call is still running, verify the exact owned session names against the actual CLI registry in the original workspace, and close only confirmed owned names. Once inactive, the user can remove that exact cache directory; never remove the cache root or another run's directory. Preserve .qa-evidence through PR delivery. Manual/shared output retention on legacy configurations is intentional until isolation is verified.

## Automated hook regression tests

The [Harness tests](../.github/workflows/harness-tests.yml) GitHub Actions workflow runs on every push and pull request, with separate Linux jobs for browser lifecycle, PR watcher, PR delivery preflight, devsync, historical analyzer, evaluation oracle and installation checker fixture suites. It can also be run manually once available on the default branch. No real browser, dev deployment, GitHub API credentials or model calls are needed. The PR watcher runs with an isolated HOME and a disabled real `gh` command.

Run locally with `python3 ClaudeCode/hooks/qa-browser-lifecycle-test.py` from the repository root, or follow the PR watcher installation/test instructions above. All relevant CI jobs must pass for confidence in the tested mechanisms; make their checks required in repository branch protection if you want GitHub to enforce that before merging. These fixture tests do not replace live headed QA or installed CLI/hook compatibility checks.

## Scoped draft PR delivery

Install the full `skills/create-pr/` directory including its `grimoire/`, the updated reviewer memory, and `hooks/pr-delivery-preflight.py` into `~/.claude/hooks/`. Python 3.9+ and GitHub CLI with REST pagination/slurp support are required. Run `python3 ClaudeCode/hooks/pr-delivery-preflight-test.py` from the repository root for the read-only fixture suite. It also runs in GitHub Actions.

Migrate while no PR delivery is active: back up local settings, remove the old `pr-default-reviewers.sh` PostToolUse and PostToolUseFailure registrations, then delete that retired installed script if present. Keep the watcher and branch guard hooks unchanged. Keep the existing default reviewer environment variables. Reload Claude Code and verify old reviewer mutations are no longer registered. Existing external delivery callers must select reviewers through the canonical create-pr skill; they must not rely on the retired post-create mutation.

The helper checks explicit github.com PR identity, draft status, paginated lookup, expected PR head and the exact remote branch SHA before new PR creation, and resolves explicit/default reviewer precedence. It performs no writes. Task ownership, remote Git history, QA provenance, staged scope and authorization are still caller responsibilities. Use explicit github.com repository targets for all delivery operations. Repeat the lookup before push and PR creation/edit as directed; the final new-PR check must compare the actual remote branch SHA to the validated commit. GitHub changes can still race between a read and a write. No new Git authority or universal Git sandbox is claimed. Smoke-test a new draft and an existing draft in an authorized repository, reviewer defaults/explicit/none, partial attachment upload recovery, current evidence and PR-watch arming before relying on the installed workflow. Existing draft review requests are preserved by default.

## PR watcher reliability update

Keep the existing three watcher hooks. Stop old watchers before installation; legacy round/seen state migrates under a short-lived per-PR lock. One polling token controls notification, not remediation. Session end clears matching tokens without signalling PIDs; cancellation is cooperative and best effort for busy state or late hook events. Operator-directed rearm can recover stale ownership within the current window; resuming the same conversation is supported. Automatic recovery uses start-if-idle for a verified new watch or rearm-if-idle for existing state. Both the command and asynchronous registration check eligibility under the existing lock; neither clears a newly registered owner or overrides a stop. A refused conditional command must not fall back to ordinary start/rearm. Automatic pushes and ordinary start/rearm cannot exceed six rounds per window. Only a user-directed restart opens another exhausted window, preserving notification IDs and prior round files. Status records ownership, not live-process proof; verify the exact PR after pushes or explicit rearm and report unconfirmed arming. If an experimental 7b build was installed, reconcile pending claims before migration.

The hook polls every 120 seconds, batches CI/CD errors and comments, and retains the 30-minute idle window, six-round cap and two current-head human approvals with verified green CI. Incomplete GitHub responses are reported, not automatically paginated. Partial creation failures report any unique URL and ask the agent to inspect and start explicitly. No SessionStart or PreToolUse tracking, execution claims or automatic recovery engine.

The hook checks the checkout branch and observed commit; actionable wakes pass the PR URL, observed identity, checkout and round file to [pr-watch-handler](skills/pr-watch-handler/SKILL.md). The receiving main agent loads the skill, assesses feedback before delegation and verifies the actual Git destination immediately before mutations. Idle/approval/incomplete-monitoring notices do not load the skill. Notification history is not completion evidence: inspect round files and `peek <url> --all` after interruption. If the skill is missing, stop remediation and recover after installing it. Install the updated skill, hook, tests, personas and PR-watch memory together; no new hook registrations or dependencies. Fixture tests verify the notification handoff, not model compliance. Live asyncRewake, skill invocation, GitHub payloads, session-end and handler permission/delegation behavior still require an authorized smoke test.
