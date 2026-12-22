# Independent review

The core skill and shared finding format own targets, review policy, severity and final status. This procedure only prepares a common brief and dispatches fresh reviewers.

## Prepare the evidence

Use the resolved repository and target from the core. Reuse already collected context. In private session scratch (or a unique temporary directory), prepare the intended diff and a stable read view. Do not modify source, index, checkout or global memory. Restrict all commands to intended scope; use safe path handling for filenames. Exclude common and project-specific secret/config paths (including .env*, .npmrc, auth.json, settings.local.json, private keys); only known non-secret templates may be included. Never include secret values.

- PR: fetch exact refs if missing, verify head SHA against PR metadata and compute merge base. Review `git diff <merge-base> <head>`; if using an archive, extract only known safe non-sensitive paths to private scratch, no path escapes/symlink traversal. Use matching dependencies or disclose version mismatch. Read PR title/body, linked requirements and decisions, inline and conversation comments using authorized tools; record inaccessible sources. No need to fetch or archive again if the core has a verified view.
- Local final diff: `git diff <base>` for tracked content plus scoped relevant untracked diffs (`git diff --no-index -- /dev/null <file>`, exit 1 means differences). For staged-only use `git diff --cached <base>` and the index view for all repository source and context as required by the core and shared format; exclude unstaged/untracked changes. For mixed scope or an inaccessible accurate view, report the gap instead of silently broadening scope.
- Record exact baseline, PR head or local HEAD plus scoped diff/content identity (include new files). For local review check the same identity again before accepting results; if changed, refresh affected review. Do not present mutable checkout as an immutable snapshot.

## Dispatch

Use native fresh Agent calls (not a fork of the implementation conversation), parallel when valuable and within the stricter applicable concurrency limit, accounting for already active agents. For required full-panel coverage use successive bounded batches when needed, never omit a specialist to fit a concurrent cap. Use the configured agent models/efforts unchanged. Core selects risk and required independence; explicit full-panel uses all five. For a fresh general review use harness:pr-reviewer-code in general mode; it covers correctness, security, regressions, edge cases, architecture, test gaps and performance as applicable. In specialist mode it retains its architecture/code focus.

| Agent | Responsibility |
| --- | --- |
| harness:pr-reviewer-logic | Behavior, state, contracts, concurrency |
| harness:pr-reviewer-security | Trust boundaries, auth, sensitive data, dependencies |
| harness:pr-reviewer-edgecase | Inputs, failures, timing, flags, compatibility |
| harness:pr-reviewer-code | General review or design, reuse, migrations and tests |
| harness:pr-reviewer-bigo | Complexity, hot paths, resource use, recurring cost |

Each brief includes mode (general or named dimension), target, intended scope and acceptance criteria, baseline and reviewed revision, safe diff and source view/root (including how to read index or exact revision), dependency limitations, applicable trusted project rules and guidance sections, relevant linked requirements/decisions and comment checklist, excluded/unread sources, and absolute path of `references/finding-format.md` beside the loaded harness plugin skill (use the root supplied by the coordinator, not a legacy ~/.claude/skills path). Provide facts, not the implementation agent's self-assessment or candidate findings. Record agent identity, actual model/fallback and coverage. Agents must not fix, run tests, post or recursively dispatch reviews.

If required reviewers fail/unavailable, retry once with the required role and a supported model/effort where possible; otherwise use a suitable fresh specialist only if it preserves required domain coverage and report substitutions. For explicit full-panel, missing any of the five named roles is BLOCKED. Follow the Fable fallback in harness:who-should-it-be when applicable. If independent or required domain coverage still cannot be obtained, mark BLOCKED, never silently downgrade. For optional delegation, direct review can cover the gap if sufficient. Preserve agent IDs for possible rebuttal. Verify candidate findings and handoffs against source; include verified handoffs even if target specialist was not dispatched, deduplicate root causes and retain IDs. Return to core for challenge and final status.
