---
name: pull-request-review
description: Read-only review of an existing pull request or local staged, unstaged and new files before a PR exists. Use only when explicitly requested by the user or explicitly invoked by light-task-runner for its local review step. Never implement, edit files, or produce patches.
---

Review the requested change for concrete defects, regressions and actionable improvements. No PR or commit is required for a local review.

This skill is read-only end to end. It reads and reports; it never fixes, pushes, replies, or resolves — on bot threads or human ones. Acting on findings is separate implementation work outside this skill, performed by the authorized caller or developer.

## Non-negotiable rules

- Never implement, edit files, or produce patch files. Reading diffs and suggesting a minimal fix as code are allowed.
- Never post anything to GitHub. PR-mode output is a draft for the developer to read and post — see `.claude/rules/pr-review-reply-convention.md`.
- Do not select this skill automatically for unrelated tasks. An explicit local review handoff from light-task-runner is supported and requires no separate PR or review authorization.

## Select the review input

- **Local diff:** use the working-tree scope supplied by the caller or requested by the user. Inspect `git status --short`, staged and unstaged diffs, and relevant new/untracked source files using read-only operations. Review the final intended change against HEAD by default, or the explicitly supplied base when committed changes are also in scope. If staged-only review is requested, review the index instead. Keep unrelated user changes outside the review and report unresolved scope ambiguity. Never stage files to review them.
- **Existing PR:** inspect the PR diff, changed files, base and head, and all comments. Review the actual proposed patch against its base. Read PR comments carefully and list each as a checklist item.

## Review workflow

1. Scan `docs/index.md` when present and read the topic page for each system the diff touches (e.g. a ZCS / event-listing change pulls in `docs/zcs/spotify-listing.md`). Read relevant source, callers and contracts.
2. Check correctness, security, regressions, edge cases, scope and project conventions. Trace concrete failure conditions.
3. Do NOT run tests. Testing and QA belong to the calling workflow.
4. Output a concise summary (no AI preamble). For a PR, make it suitable for the developer to post as a PR reply; for local changes, return findings directly to the caller.
5. For each issue, add a severity score out of 10 and order by severity descending.
6. Avoid NIT comments or feedback with score < 5. Say when no actionable findings were identified; do not equate that with runtime verification.

## Only report what the change introduces

Would this be equally broken on the relevant baseline? Then drop it. Check the baseline before claiming otherwise: PR base for PR review; HEAD or the supplied base for local review. Include issues newly introduced or newly reachable by the scoped changes.

## One block per issue

Title + severity, then:

- **Problem:** what breaks, under 30 words.
- **Line:** `path/File.php:NN` + the offending code.
- **Fix:** the minimal edit, as code.

Code doesn't count toward the word limit. No alternatives, no caveats.
