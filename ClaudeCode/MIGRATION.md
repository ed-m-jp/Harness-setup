# Verify and migrate an existing installation

Use this once before an upgrade, then after the approved changes. This is an operator-run diagnostic, not an installer, runtime hook, skill or source of authority. No automatic copy, removal, settings edit or history scan.

## 1. Capture the installed baseline

Use a trusted local full Git checkout of this repository with the reviewed candidate and the known earlier commits available locally. Python 3.9+ and Git are sufficient; no Claude session, API key or model call is required. From the repository root:

```sh
python3 ClaudeCode/tools/check_installation.py --revision HEAD
# Require installed tools when you use them:
python3 ClaudeCode/tools/check_installation.py --revision HEAD --require-devsync --require-managed-browser
```

The reference is the selected committed Git tree, not uncommitted source files. Record the resulting reference SHA. The checker uses the effective configuration directory indicated by `CLAUDE_CONFIG_DIR` (otherwise ~/.claude) and ~/.local/bin by default; use `--config-dir` and `--bin-dir` for explicit alternative roots. With custom roots or command paths, check the actual resolved hook/helper paths separately: the template uses ~/.claude, and a template match alone does not establish where a command will execute. The comparison revisions default to the pinned A/B/C checkpoints in the evaluation pack. Repeat `--previous REV` to replace that comparison set with known prior revisions of your choice. Unavailable comparison revisions are reported; do not assume unfamiliar files are local modifications. No fetch/install is performed by the checker; use a complete local checkout, not an on-demand/partial clone.

| Status | Interpretation |
| --- | --- |
| match | Exact source bytes, or the selected settings comparison matches the reference |
| missing / optional_missing | Expected file absent; optional installation aids, personal profile reference and non-required tool components are distinguished |
| matches_previous | Exact bytes of a selected comparison revision; review before updating |
| different | Unrecognized bytes or selected settings drift; may be an intentional local change or another revision |
| retired_present | Known retired file/directory or named hook still present; reconcile before removal |
| unsafe | Symlink, nonregular file, oversized/unreadable file or invalid settings; investigate locally |
| configured / not_configured | Reviewer defaults present with valid syntax, or both values absent/empty in that layer |
| incomplete / invalid | Reviewer configuration requires investigation |

Exit 0 means no reported nonoptional discrepancies and no unavailable comparison revisions; exit 1 means review is required; exit 2 means the reference check could not be completed. Intentional customizations can remain different. Review and record their disposition instead of forcing everything to match.

The full expected global file inventory includes CLAUDE.md, MEMORY.md, tracked memory notes, agents, skills **including their nested references and Grimoires**, hooks and devsync. The checker reads known paths only, with a 4 MiB per-file limit; it does not enumerate arbitrary local additions or inspect project memory, transcripts, credentials, browser profiles or state. It rejects symlinks inside the selected roots. Use trusted, quiescent directories; this is not a sandbox against concurrent filesystem changes. The output includes only known relative component names, statuses and selected source SHAs, not installed contents, local hashes, raw paths, reviewer logins or environment values. Keep it local unless sharing is approved.

Settings comparisons are deliberately selective: expected watcher/branch guard registrations (event, matcher, command and other hook fields, including duplicate occurrences), known retired hook names, model/effort settings, default permission mode and missing template deny rules. The reviewer-default pair is checked separately in settings.env and the calling shell; a layer with no defaults is allowed. This is syntax/presence checking, not proof of effective environment precedence, current GitHub access, actual command resolution, loaded skills, hook execution or policy compliance. Custom hook wrappers, renamed legacy hooks, project/local/managed settings, plugins and external callers need separate inspection. No project configuration is changed or read here.

## 2. Reconcile before installing

Stop affected QA/delivery sessions and old watchers through their documented scoped controls; preserve active state, notification/round files and evidence. Back up only the affected installed files and settings to a private location outside loaded context, using your normal approved backup procedure. Keep local-only skills, memories, actual permission grants, custom hooks and unrelated settings.

- Merge the revised global instructions and memory index/notes rather than replacing local knowledge or broadening authority. Preserve stricter applicable project constraints. Install complete updated skill directories and agent definitions; do not leave stale references or retired entry points in the active skill path. Check external callers of the former panel and review-handoff before retiring their installed copies. The Light delivery skill is renamed from `light-task-runner` to `pimp-my-code`, with unchanged execution and authority. Reconcile any local edits into the new skill, update project instructions, permission rules and external callers referencing the old name, and move the obsolete installed directory out of active skill discovery after backup. Reload and verify `/pimp-my-code` is available and the old command is absent; do not keep both names active. Preserve actual permissions; the rename does not grant new authority.
- Compare the installed watcher and guard with their reviewed source. Preserve actual local behavior such as worktree-aware checkout selection; reconcile it with the hardened identity, ownership, rearm and window handling before replacing an existing locally modified watcher. Do not assume the repository includes that local customization. If its behavior or integration tests are unavailable, block that component's migration rather than overwrite it.
- Preserve the actual previously approved default reviewer owner/list from the old hook, local settings and shell configuration. The new preflight reads PR_DEFAULT_REVIEWERS_OWNER and PR_DEFAULT_REVIEWERS; migrate to that pair when needed. Confirm the actual effective values privately in the intended Claude environment and use the reviewed preflight's read-only reviewers command on the authorized repository; compare defaults, explicit choices and explicit none against the previous behavior. An empty list may be intentional; missing values are not proof that no reviewers were configured before. Remove the retired post-create reviewer registrations only after the replacement behavior is accounted for. Keep human merge authority and installation-specific standing permission records.
- Follow the [component instructions](README.md) for watcher and scoped draft delivery, devsync and managed browser lifecycle. Browser policy and auth origins must be explicitly reviewed for each participating project; never copy another project's authority. Preserve existing local login guidance; remove only the known obsolete broad cleanup hook, not unrelated project hooks or personal profiles. If a persistent profile was needed, keep managed isolated QA blocked until safe authentication is demonstrated.
- Decide the actual starting permission mode with the operator. The template retains Plan Mode; an authorized autonomous task needs a compatible execution mode but never bypasses permissions. Preserve legitimate local routing and limits; do not lower model effort or weaken denies just to match the template.

Apply only reviewed changes, then rerun the checker against the exact same reference SHA. Compare before/after results and account for all required missing components, unresolved drift and retired entries. Do not treat this report as authority to install or delete files.

## 3. Validate the installed harness

Run the deterministic fixture suites in CI and the applicable local tests. Reload Claude Code and inspect /hooks, /context and actual skill/agent availability in a fresh session. Verify effective model, effort, permissions, actual hook command paths and CLI/tool compatibility. Check the project-specific precedence and knowledge migration separately. Smoke-test an approved isolated headed browser batch, the watcher lifecycle (including local worktrees if applicable), reviewer selection and a complete authorized disposable draft PR with corrective review/QA freshness and human-only merge. No production or unapproved shared writes.

Only after the actual installed behavior is verified should you run the [comparative evaluation](../evaluation/README.md) against matched conditions. Static consistency is not a runtime PASS or evidence of quality/efficiency improvement.

Checker regression tests (temporary fixture repositories only):

```sh
(cd ClaudeCode/tools && python3 -m unittest -v test_check_installation)
```
