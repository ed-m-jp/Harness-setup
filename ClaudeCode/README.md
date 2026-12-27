# Claude Code harness

A private native plugin for engineering planning, implementation, independent review, behaviour-driven QA and scoped draft PR delivery. Single source of truth: the existing skills, agents, Grimoires, hooks and deterministic tools in this directory. See [skill catalogue](skills/README.md) and [migration guide](MIGRATION.md).

## Install and update

- **Fresh installation:** follow prerequisites, isolated pilot and native marketplace installation below.
- **Migrating a standalone harness:** follow [migration guide](MIGRATION.md); use the legacy checker only for the pre-plugin inventory.
- **Updating the plugin:** review the target commit, stop affected sessions, update natively, reconcile local policy and run the read-only plugin checker below before the live smoke checks.

Requires Claude Code 2.1.354 or later (verify actual compatibility), Linux/WSL, Git, Bash 4.4+, Python 3.9+, jq, flock, timeout and authenticated gh. Devsync also needs rsync/SSH and its local config; browser QA requires compatible headed playwright-cli. Install prerequisites separately through approved procedures.

macOS PR-watcher compatibility is checked separately in CI; full macOS harness support still requires the live migration pilot. The system Bash 3.2 is insufficient. With Homebrew, install the missing prerequisites as needed (`brew install bash flock jq`) and make the newer Bash, flock and a compatible timeout available on PATH **before launching Claude Code**. Keep the system timeout if available. Only if it is missing, install coreutils and append its gnubin directory rather than placing GNU utilities ahead of macOS system tools. For example, in the launch shell:

```sh
export PATH="$(brew --prefix bash)/bin:$PATH"
if ! command -v timeout >/dev/null 2>&1; then
  brew install coreutils
  export PATH="$PATH:$(brew --prefix coreutils)/libexec/gnubin"
fi
bash --version
python3 --version
command -v flock timeout jq
```

Verify the same commands resolve inside the Claude Code session. The branch/PR guard requires Python and blocks on hook failure; repair missing dependencies before continuing. It recognises common literal command forms, not arbitrary shell programs (including here-documents, substitutions and wrappers); unsupported syntax is outside its scope. A prior skill load never establishes current task authority. Browser installation and external publication require separate approval; reconcile old broad npm/npx, Linear and Chrome DevTools grants in the effective configuration. Install Python 3.9+, Git and authenticated gh separately if missing. Do not assume the remaining harness workflows are macOS-compatible merely because the watcher fixtures pass.

For local isolated testing, from repository root:

```sh
claude plugin validate .
claude plugin validate ./ClaudeCode
claude --plugin-dir ./ClaudeCode
```

After reviewing and merging the plugin candidate and completing the migration pilot, register the private catalogue using Git credentials:

```text
/plugin marketplace add ed-m-jp/Harness-setup
/plugin install harness@edward-harness
/plugin enable harness@edward-harness
```

Do not activate alongside the legacy manual harness. Confirm exact installed revision, computed version, enabled hooks and loaded components. This Git-hosted plugin intentionally omits `version` from both `plugin.json` and the marketplace entry so Claude Code tracks Git revisions instead of retaining an unchanged explicit-version cache. Do not introduce a fixed version or custom updater. Review the target commit before updating; keep automatic marketplace updates disabled for controlled rollouts. Use native marketplace/plugin update commands, verify the installed revision matches the reviewed commit, then reload and repeat applicable smoke checks. If the revision cannot be verified, do not assume the update succeeded. Stop affected sessions before changing versions; preserve state and have a reviewed rollback revision. The catalogue is private; no listing in a public marketplace is required. If later adding to an external catalogue, use a reviewed `git-subdir` entry and keep visibility/access restrictions intact.

## Local policy and configuration (required)

Claude Code does not automatically load the plugin-root [CLAUDE.md](CLAUDE.md), [MEMORY.md](MEMORY.md) or personal memory files. Reconcile these into your actual user configuration; do not replace local knowledge. Use `harness:` namespaced skills and agents. Merge only reviewed keys from [local/settings.example.json](local/settings.example.json) into effective local settings. In particular use `"attribution": false`; verify effective values in the intended session. Keep project/managed settings, existing permissions, unrelated plugins, personal paths, reviewer defaults, browser auth, model/effort and approved local customizations. Templates are references, not plugin-supplied permissions. Never copy another installation's permission grants or private values. Keep the global policy active, including human-only merge/ready authority. No plugin activation alone grants write permissions.

Before copying the optional local `workflow-logs` marketplace setting, replace `/absolute/path/to/workflow-logs` with its actual absolute directory path on this machine. Enable the example status line only if `~/.claude/statusline-command.sh` exists locally.

The plugin [hook registrations](hooks/hooks.json) are native; do not copy them into user/project settings. [Project settings example](projectSetting/settings.json) contains local permissions guidance, not hooks. Keep user/project denied paths and approved permissions; use narrower patterns as needed. Hook scope and tool permissions do not enforce all network boundaries.

## Commands

```text
/harness:pimp-my-code <task>
/harness:pimp-my-code Implement the approved PLAN.md
/harness:pimp-my-code Implement step 3 of PLAN.md
/harness:who-should-it-be
/harness:interview-planner <task>
/harness:less-is-more [scope or diff]
/harness:why <behaviour, symbol or decision>
/harness:pull-request-review local
/harness:pull-request-review local staged-only
/harness:qa-planner <task or PR>
/harness:create-pr
/harness:pr-watch-handler
/harness:context-audit
/harness:handoff [optional next-session focus]
/harness:harness-audit reflect
```

Pimp-my-code adapts to Light, Standard and Deep work. It reuses applicable approved plans, coordinates scoped steps and PR dependencies, and delegates only when beneficial. An intermediate step does not imply PR authority; Deep work without an approved plan waits for approval. Independent readability and simplification inspection precedes final verification of source changes; review, QA, delivery and human merge gates remain unchanged. Why is a read-only foreground fork on demand. Replace old `/harness:no-comments` calls with `/harness:less-is-more`.

Use actual installed plugin root supplied by skill context for bundled commands, not a hard-coded cache directory. Claude Code expands the plugin root inside skill and agent content and hook configuration; it is not a general Bash environment variable. PR-watch status/peek and conditional recovery use the bundled script, e.g. `bash "<installed-plugin-root>/hooks/pr-watch.sh" status`. Ordinary start/rearm/restart are deliberately operator-directed; conditional commands preserve owners/stops/exhaustion. Watch state remains under the existing private user state root, not the versioned plugin cache. Verify local worktree customizations and reviewer settings before switching.

For browser QA, configure approved project-local `.claude/qa-browser.local.json` from [example](projectSetting/qa-browser.example.json), with exact non-production target and auth origins and explicit production host exclusions. Keep it locally ignored, never upload or sync it. Preserve approved local manual guidance at `.claude/hook-rules/qa-browser.md` (see [example](hook-rules/qa-browser.md)). Managed browser QA always requires startup namespace/config and current approved policy; missing or invalid policy or startup blocks. Manual browser use in unconfigured projects is unchanged; configured-project guidance remains required. Browser lifecycle is a guard, not a sandbox; headed only, no production, no unauthorized shared writes, no uncontrolled browser cleanup.

Devsync invokes the bundled script with the existing trusted per-repo config in `~/.config/devsync` (or configured location). Preserve dry-run, deletion review, partial-transfer failure/recovery, evidence and deployment checks. No config, no real sync. The plugin's devsync must not compete with a legacy executable; check actual command resolution. Do not move machine-specific config into the plugin.

Existing detailed operational contracts, legacy installation and troubleshooting examples remain available in the [last standalone setup guide](https://github.com/ed-m-jp/Harness-setup/blob/ce8c10eb10b0d4b12d4d68085b590d333357a369/ClaudeCode/README.md). Use the current plugin skills/hooks for actual commands; do not execute the legacy copy/register instructions. The [evaluation pack](../evaluation/README.md) remains external to the installed plugin's runtime context. The standalone installation checker is retained for pre-migration comparisons, not for cache installation.

## Validation

From a reviewed checkout, run the read-only plugin inventory (use the actual installed root observed in Claude Code, not a guessed cache path):

```sh
python3 ClaudeCode/tools/check_plugin_installation.py \
  --revision <reviewed-commit-sha> \
  --plugin-root <installed-plugin-root> \
  --project <project-root>
```

The checker compares selected runtime files against the reviewed Git revision and reports configured plugin enablement, policy/memory drift, potential duplicate hook registrations, required binary availability, attribution configuration and optional QA/devsync prerequisites. It does not execute Claude, hooks, network commands or authentication checks. Effective runtime settings, managed overrides, live hook registration, loaded instructions and readiness remain unknown until checked in-session. Sensitive setting values are never printed. Use `--config-dir` for a non-default Claude configuration directory; `--source` selects the reviewed local Git checkout. A nonzero result requires investigation, not automated repair. Local policy/memory differences may be intentional; reconcile, do not overwrite. A zero exit is not runtime acceptance.

The example `permissions.defaultMode: plan` starts sessions in Plan Mode; leave it explicitly before even a Light edit, and do not bypass it through delegation.


Repository fixture tests cover deterministic watcher, delivery, browser lifecycle, sync, analyzer, oracle and installation logic. The plugin packaging fixture checks manifests, registration paths, agent/skill counts, absence of plugin-root settings, and the branch guard against a temporary transcript. See [migration guide](MIGRATION.md) for live compatibility and operational acceptance. No claim of live equivalence, successful installation or token savings until measured.

## Model allocation

The [investigation decision record](../evaluation/model-allocation.md) records the reported 66-run benchmark and conservative routing decision. Merge new model settings only where the tested versions are authorized and supported; retain older model entries and user/provider overrides as appropriate. Main Sonnet defaults to Medium, but Standard implementation requests High; explicit QA agents use Medium and edge-case review uses High. The reusable reviewer loads assigned domain guidance; explicit full-panel still dispatches five independent instances. The model router selects Sonnet High for edge cases and Opus High for other review domains; adversary defaults to Opus High, reserving Fable High for exceptional complexity. Verify actual model and effort, including per-invocation, environment and managed settings precedence. Do not force all agents to one model. Keep Code Mode as a separately validated installation setting and avoid broad instruction compression based only on source size.
