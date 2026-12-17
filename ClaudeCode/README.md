# Claude Code setup

## Install the PR review watcher

The watcher follows a pull request after it opens and wakes Claude Code when new review comments, failing CI checks, or merge conflicts need attention.

### 1. Check prerequisites and copy the scripts

Run the commands from this `ClaudeCode/` directory in Linux or WSL. Check that all three scripts are present in [hooks/](hooks/) and that the tools are available.

```bash
gh auth status
jq --version
git --version
command -v setsid
```

Stop if a script or tool is missing, or if GitHub authentication fails. Use `gh auth login` to sign in and your package manager to install missing tools. On Debian, `sudo apt install jq` installs jq.

Ask what name the watcher should use. The scripts address Edward by default. For a different name, edit the installed `pr-watch.sh` and replace each occurrence of `Edward`.

```bash
mkdir -p ~/.claude/hooks
cp hooks/pr-watch.sh hooks/pr-watch-session-end.sh hooks/pr-watch-test.sh ~/.claude/hooks/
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

Expect `46 passed, 0 failed`. The suite uses a temporary Git repository and fake GitHub responses. If it reports a failure, share the `FAIL` lines and stop.

### 4. Confirm permission to push

Ask whether the watcher may commit and push review fixes and merge the base branch into the PR branch to resolve conflicts without asking each time. Record approval in the user's `CLAUDE.md` or memory. If approval is absent, the watcher can still report findings and ask before committing or pushing. Draft replies to human review threads for the user. Leave marking the PR ready and merging the PR to the user.

### 5. Reload and use the watcher

Restart Claude Code or open `/hooks` to load the registrations. A PR opened through `gh pr create` starts watching automatically. For an existing PR, start watching only when asked.

| Command | Behavior |
| --- | --- |
| `bash ~/.claude/hooks/pr-watch.sh start <pr-url>` | Watch an existing PR |
| `bash ~/.claude/hooks/pr-watch.sh status` | List watched PRs |
| `bash ~/.claude/hooks/pr-watch.sh peek <pr-url>` | Preview what the watcher would report |
| `bash ~/.claude/hooks/pr-watch.sh stop <pr-url>` | Stop watching a PR |
| `bash ~/.claude/hooks/pr-watch.sh prune` | Clear state for merged, closed, or stale PRs |

## Other files in this setup

- [CLAUDE.md](CLAUDE.md) imports [MEMORY.md](MEMORY.md). Place both in `~/.claude/` with the `memory/` directory so the index links resolve.
- `agents/` and `skills/` hold reusable agents and skills. For projects using the QA browser hooks, copy the QA entries from [projectSetting/settings.json](projectSetting/settings.json) and put [qa-browser.md](hook-rules/qa-browser.md) in the project's `.claude/hook-rules/` directory.
- To enable the branch and PR guard, copy `guard-branch-pr-create.sh` and the `create-pr` skill, then merge its `PreToolUse` registration from [settings.json](settings.json). The guard expects `/create-pr` when creating branches or PRs.
- For automatic review requests, copy `pr-default-reviewers.sh` and merge its `PostToolUse` and `PostToolUseFailure` entries. In the local settings' `env` object, set `PR_DEFAULT_REVIEWERS_OWNER` to the GitHub organization and `PR_DEFAULT_REVIEWERS` to comma-separated GitHub logins.
