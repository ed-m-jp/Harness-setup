---
name: create-pr
description: Create or update a scoped draft pull request when delivery is authorized under the global policy, including explicit Light-task-runner invocation.
---

Deliver one authorized, scoped draft PR. Follow CLAUDE.md authority; automatic skill selection grants none. Never mark ready, merge, force push, commit unrelated work, credentials, .qa-evidence/ or .playwright-cli/. No broad staging (git add -A, -u, . or directories). No Co-Authored-By, Generated with Claude Code footer, AI Generated Description marker or AI tagline.

## Before any Git mutation

1. Resolve task, ticket/Sentry or No Linear, intended files, base repository/branch, current branch and exact push remote/head repository/ref from available context. Inspect git status, staged diff, intended diff including new files, and remote refs/history. Ask only unresolved material scope, ticket, base, authority or evidence questions together. Explicit file lists are final, not permission to stage mixed unrelated edits. Block unrelated staged or inseparable mixed changes. Never assume an existing branch or remote history belongs to this task.
2. Run the installed read-only helper: `python3 ~/.claude/hooks/pr-delivery-preflight.py lookup <base-owner/repo> <head-owner/repo> <head-ref> <base-ref>`. It distinguishes no matching open PR from failed/ambiguous lookup and rejects non-draft or mismatched targets. For an existing draft inspect title, body, task references and actual diff; establish task ownership beyond branch name or No Linear. Record its number/head SHA (or none/none). Stop on errors or unrelated scope; do not change branches or draft state to bypass. Check remote branch identity/history separately even when no PR exists. Missing helper or unsupported host/CLI is a blocker.
3. Required independent QA must satisfy qa-planner/references/evidence-format.md: current change/deployment, required coverage, actual observations, readable evidence and provenance. Complete missing sync/build/QA before delivery. Backend-induced user-facing regressions require headed browser QA too. FAIL blocks unless explicitly authorized and caller policy permits; record the exception, never call it PASS. Non-visual checks need actual evidence, not decorative screenshots. Required browser scenarios need relevant current shareable visual evidence (at least one meaningful artifact). Select only artifacts from the current report. If attachments are needed, Read grimoire/attachments.md now and prepare them before any Git mutation.
4. Resolve reviewers for a new PR with `python3 ~/.claude/hooks/pr-delivery-preflight.py reviewers <base-owner/repo>`. When the user specifies reviewers, resolve exact logins (investigate ambiguous names, ask if unresolved), then pass `--explicit "a,b"`; `--explicit ""` means explicitly none. Explicit selection overrides configured defaults. Verify selected identities and repository access before mutation. Pass exactly that list as --reviewer when nonempty. Existing draft: preserve review requests unless an explicit authorized change is requested; don't reapply defaults.
5. Read ~/.claude/memory/feedback_write_as_me.md and prepare title/body/attachments in scratchpad after QA. Fetch existing body if applicable; preserve user notes/screenshots. Check all preflight requirements, including evidence and final reviewer/attachment lists. Pin intended changed content (including untracked) and expected remote ref; revalidate affected checks if content or evidence changes.

## Delivery

- Reuse the scoped current branch where appropriate. Create a branch only when authorized and needed (e.g. default branch); use <ref>_<what-it-does>, lowercase, max 40 characters, ticket with underscore or no_linear, hyphenated summary, no user prefix. Check staged state again; stage only explicit task files and verify staged content matches tested scope before committing. Commit title only, existing Git identity.
- Immediately before push repeat lookup with `--expect-number <number-or-none> --expect-sha <sha-or-none>`; verify local committed content matches QA and remote ref has not unexpectedly changed. Push only the verified remote/ref, no force. If SSH fails, establish whether push succeeded before authorized HTTPS retry using `-c credential.helper='!gh auth git-credential'`. Recheck target after push: existing PR must still be the same open draft with the pushed SHA; new PR must still have no match. Unexpected state or failed lookup blocks further mutation.
- Existing draft: fetch latest body and preserve user additions; edit only the verified PR number in the explicit repository using `gh pr edit <number> --repo <base-owner/repo> --body-file <file>`. Recheck identity/head and current body before editing. New: `gh pr create --draft --repo <base-owner/repo> --base <base-ref> --head <head-ref> --title <title> --body-file <file>` and prepared reviewer flags. For an authorized fork use supported explicit owner:branch syntax; if the CLI cannot express the verified target, stop rather than permit implicit forking/pushing. Use prepared attachments per Grimoire if applicable.
- Verify actual PR identity, head SHA, draft status, current description, reviewer requests and attachments. On failed create/ambiguous response, repeat lookup and inspect returned identity before any retry; never blindly create twice. Preserve user additions on subsequent description refreshes; report actual completed checks and outstanding validation, not a changelog. On post-push failure report the existing commit/PR and exact blocker; do not roll back or change unrelated resources. Separate PR-watch standing authority is unchanged.

## Title and body

Work repo title: [Ref][Area] Imperative summary, Ref = ticket, Sentry short ID or No Linear. British English, sentence case, about 50 characters after tags, no trailing period.

Four headings in order. Entire body and captions follow writing-style memory, plain first person, no em dashes.

- What and Why: problem then fix, 2–3 sentences, aim <=80 words including at most three short bullets for non-obvious trade-offs, migration or gaps. Up to 150 only for essential reviewer information; explain the exception to the user.
- Tasks (Linear/Sentry): full URLs one per line, or none.
- Test Plan: actual verification and remaining checks; dev + agentic-qa only if performed. Record authorized exceptions.
- Screenshots: short lowercase captions and current evidence per Grimoire, or Not applicable (non-visual QA) when none required.

Return the PR link only on successful delivery; include material blockers, exceptions or required follow-up otherwise.
