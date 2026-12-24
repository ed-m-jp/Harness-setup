# Independent review

The core skill and shared finding format own targets, review policy, severity and final status. This procedure only prepares a common brief and dispatches fresh reviewers.

## Prepare the evidence

Use the resolved repository and target from the core. Reuse already collected context. In private session scratch (or a unique temporary directory), prepare the intended diff and a stable read view. Do not modify source, index, checkout or global memory. Restrict all commands to intended scope; use safe path handling for filenames. Exclude common and project-specific secret/config paths (including .env*, .npmrc, auth.json, settings.local.json, private keys); only known non-secret templates may be included. Never include secret values.

- PR: fetch exact refs if missing, verify head SHA against PR metadata and compute merge base. Review `git diff <merge-base> <head>`; if using an archive, extract only known safe non-sensitive paths to private scratch, no path escapes/symlink traversal. Use matching dependencies or disclose version mismatch. Read PR title/body, linked requirements and decisions, inline and conversation comments using authorized tools; record inaccessible sources. No need to fetch or archive again if the core has a verified view.
- Local final diff: `git diff <base>` for tracked content plus scoped relevant untracked diffs (`git diff --no-index -- /dev/null <file>`, exit 1 means differences). For staged-only use `git diff --cached <base>` and the index view for all repository source and context as required by the core and shared format; exclude unstaged/untracked changes. For mixed scope or an inaccessible accurate view, report the gap instead of silently broadening scope.
- Record exact baseline, PR head or local HEAD plus scoped diff/content identity (include new files). For local review check the same identity again before accepting results; if changed, refresh affected review. Do not present mutable checkout as an immutable snapshot.

## Dispatch

Use native fresh Agent calls (not a fork of the implementation conversation), parallel when valuable and within the stricter applicable concurrency limit, accounting for already active agents. For required full-panel coverage use successive bounded batches when needed, never omit a specialist to fit a concurrent cap. Invoke harness:who-should-it-be before dispatch. All dimensions use fresh harness:pr-reviewer instances; core selects coverage, not a fixed team. Full-panel requires five distinct instances, one per domain. General mode covers all applicable dimensions; specialist mode loads only its assigned Grimoire. Apply the router's actual model/effort controls; record requested and resolved values, not just the brief.

| Mode/domain | Responsibility |
| --- | --- |
| logic | Behavior, state, contracts, concurrency |
| security | Trust boundaries, auth, sensitive data, dependencies |
| edgecase | Inputs, failures, timing, flags, compatibility |
| code (general or specialist) | General review or design, reuse, migrations and tests |
| bigo | Complexity, hot paths, resource use, recurring cost |

Each brief includes explicit mode/domain and the corresponding absolute installed domains/<domain>.md path (general uses code.md), target, intended scope and acceptance criteria, baseline and reviewed revision, safe diff and source view/root (including how to read index or exact revision), dependency limitations, applicable trusted project rules and guidance sections, relevant linked requirements/decisions and comment checklist, excluded/unread sources, and absolute path of `references/finding-format.md` beside the loaded harness plugin skill (use the root supplied by the coordinator, not a legacy ~/.claude/skills path). Provide facts, not the implementation agent's self-assessment or candidate findings. Record distinct agent ID, assigned domain, actual model/effort or verification gap, fallback and coverage. Agents must not fix, run tests, post or recursively dispatch reviews.

If a required reviewer fails/unavailable, retry once in the same domain with a supported model/effort per harness:who-should-it-be. A suitable fresh substitute must preserve tool boundaries, assigned expertise and independent coverage; disclose substitutions. For explicit full-panel, missing any of the five independent domain results is BLOCKED. If independent or required domain coverage still cannot be obtained, mark BLOCKED, never silently downgrade. For optional delegation, direct review can cover the gap if sufficient. Preserve agent IDs for possible rebuttal. Verify candidate findings and handoffs against source; include verified handoffs even if target specialist was not dispatched, deduplicate root causes and retain IDs. Return to core for challenge and final status.
