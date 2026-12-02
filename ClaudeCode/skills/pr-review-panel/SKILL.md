---
name: pr-review-panel
description: Experimental multi-reviewer PR review. Runs Logic, Security, EdgeCase, Code and BigO reviewer subagents in parallel on a GitHub PR or the uncommitted working tree, has an adversary subagent try to disprove each finding scored 7 or more, lets each reviewer concede or defend, verifies what is left and prints one section per reviewer with findings. Manual-only, run as /pr-review-panel <pr-number|pr-url|local>. Never edits files or posts to GitHub.
argument-hint: <pr-number|pr-url|local>
disable-model-invocation: true
---

# PR Review Panel (experimental)

Target: `$ARGUMENTS`

Five read-only reviewer subagents (`.claude/agents/pr-reviewer-*.md`) each own one dimension, and `pr-reviewer-adversary` tries to disprove their findings scored 7 or more. You collect the context, dispatch the reviewers in parallel, run one challenge and rebuttal round, verify what is left and print the result. Their shared rules, severity scale, output and rebuttal formats live in `references/finding-format.md`.

## Rules

- Never edit, create or delete repo files. Never post to GitHub (`gh pr comment`, `gh pr review`, `gh api` writes). Never run tests, builds or `artisan`.
- Never call AWS. Never read `.env` files.
- Assume new environment variables will be set.

## 1. Resolve the target

- PR number or URL → **PR mode**. Run `gh auth status`; if it fails, stop and tell the user to run `gh auth login`.
- `local` → **Local mode**. If `git status --porcelain` is empty, stop: nothing to review.
- Empty → ask for a PR number or `local`.

Work dir `$WORK`: the session scratchpad directory if one is listed, otherwise `mktemp -d`.

## 2. Collect context

Send git stderr to `$WORK/git.log` on every git command below (CRLF checkouts print one warning per file); show its tail only on a non-zero exit.

`<pathspec>` keeps local config and secrets out of everything sent to reviewers: `':(exclude,glob)**/.env' ':(exclude,glob)**/.env.*' ':(exclude,glob)**/.npmrc' ':(exclude,glob)**/auth.json' ':(exclude,glob)**/settings.local.json' ':(exclude,glob)**/*.pem' ':(exclude,glob)**/*.key'`. Committed env templates are added back with `':(glob)**/.env*.example'`.

**PR mode**
1. `gh pr view <n> --json number,title,body,url,baseRefName,headRefOid,headRefName,commits,files`
2. `git fetch origin <baseRefName> pull/<n>/head`. If it fails, stop and show the error: findings can't be verified without the PR head.
3. Diff: `git diff origin/<baseRefName>...<headRefOid> -- . <pathspec> > $WORK/diff.patch`, then add the templates back: `git diff origin/<baseRefName>...<headRefOid> -- ':(glob)**/.env*.example' >> $WORK/diff.patch`. Note which changed files from `files` the pathspec excluded (names only) for the header.
4. Comments: `gh pr view <n> --comments` (conversation) and `gh api repos/{owner}/{repo}/pulls/<n>/comments --paginate` (inline). Skip status bots (CI, deploy previews, Linear/Sentry link bots); keep human and AI code-review comments.
5. `Root` (where reviewers read code): the repo root if `git rev-parse HEAD` equals `headRefOid` and `git status --porcelain` is empty; otherwise `mkdir -p $WORK/tree && git archive <headRefOid> | tar -x -C $WORK/tree` and `Root` is `$WORK/tree`. It writes nothing to `.git` and needs no cleanup. It has no `vendor/` or `node_modules/`: reviewers read those from the repo root, and the brief says when the PR changes `composer.lock` or `package-lock.json`.
6. Linked sources: ticket IDs (`[A-Z]+-[0-9]+`, e.g. `ZAI-123`) and Linear, Sentry, Notion, Figma, GitHub issue and PR links in the PR title, body, branch name, commit messages and comments. Read each: Linear description and all comments, Sentry issue details, Notion page and Figma node with their MCPs, GitHub issue or PR body and comments with `gh`. The latest decision in a ticket thread overrides its description. A source you cannot read (MCP not connected, no access) is listed as unread.

**Local mode**

1. Tracked changes: `git diff HEAD -- . <pathspec> > $WORK/diff.patch`, then add the templates back: `git diff HEAD -- ':(glob)**/.env*.example' >> $WORK/diff.patch`.
2. Untracked files: `git ls-files --others --exclude-standard -- . <pathspec>`, then append each with `git diff --no-index -- /dev/null <file> >> $WORK/diff.patch` (exit code 1 is expected).
3. Note which changed files the pathspec excluded (names only, from `git status --porcelain`) for the header.
4. `Root` is the repo root. PR comments: none.
5. Linked sources: a ticket ID in the current branch name, read as in PR mode.

## 3. Build the brief

- Changed files with +/- counts: `git apply --numstat $WORK/diff.patch`.
- Docs: read `docs/index.md` and pick the pages for each system the diff touches (event state → `docs/event-state-machine.md`, player → `docs/video-player.md`, permissions → `docs/user-permission-system.md`, …). Always include `docs/repo-map.md`.
- PR comments as a checklist: author, `path:line` when inline, the ask in a few words.
Every reviewer gets the same brief:

```
Mode: PR #<n> <url> | local uncommitted changes
Root: <path>
Repo root: <path of this checkout><; the PR changes composer.lock / package-lock.json, so local vendor/ or node_modules/ may differ>
Diff: <$WORK/diff.patch>
Finding format: <absolute path of references/finding-format.md in this checkout>
Changed files:
<numstat lines>
Excluded from diff: <names; in PR mode these files are committed in the PR, contents withheld | none>
PR title and description: <text | n/a>
Linked sources: <per source: ID or link, the problem and the latest decision, a few lines | none>
Unread sources: <links | none>
PR comments: <checklist | none>
Relevant docs: <paths relative to Root>
```

## 4. Dispatch

If the diff only changes docs or markdown (`*.md`), dispatch no agents: review it yourself against each reviewer's Check list (`.claude/agents/pr-reviewer-*.md`), skip steps 5 and 6, verify per step 7 and print the step 8 output.

Otherwise, in one message, call the Agent tool once per reviewer so they run in parallel:

| subagent_type | Section |
|---|---|
| `pr-reviewer-logic` | Reviewer-Logic |
| `pr-reviewer-security` | Reviewer-Security |
| `pr-reviewer-edgecase` | Reviewer-EdgeCase |
| `pr-reviewer-code` | Reviewer-Code |
| `pr-reviewer-bigo` | Reviewer-BigO |

If an agent type is not found, stop and tell the user to restart Claude Code (agents load at session start).

Keep each reviewer's agent ID from its result; step 6 resumes it.

## 5. Challenge

Only findings and `Handoff` lines scored 7 or more are challenged; the rest go straight to step 7. Skip to step 7 if there are none.

1. Give each challenged finding an ID: its section letter (`L`ogic, `S`ecurity, `E`dgeCase, `C`ode, `B`igO) plus its number (`L1`, `S2`). `Handoff` lines get the raising section's letter, `H` and a running number (`SH1` is the first Handoff from Reviewer-Security).
2. Dispatch one `pr-reviewer-adversary` agent with the brief from step 3 plus:

```
Findings:
<ID>
<challenged finding or Handoff line, verbatim>
...
```

## 6. Rebuttal

For each reviewer with at least one `Refuted` or `Overstated` verdict, send its agent ID the adversary's blocks for its own IDs with `SendMessage`, verbatim, ending with `Answer per the Rebuttal section of the finding format.` Send them all in one message so they run in parallel. Reviewers whose findings were all `Upheld` are not resumed. One round only: the adversary never sees the rebuttals.

If `SendMessage` is unavailable or a resume fails, settle that reviewer's challenges yourself in step 7, weighing the adversary's evidence against the finding's own.

## 7. Verify

Settle challenges first, per ID:
- `Upheld`, or not challenged → run the checks below.
- `Concede` → drop.
- `Revise` → take the new score, then run the checks below.
- `Defend` → open the adversary's and the reviewer's evidence under `Root`. Keep the finding only if the defense answers the specific claim the adversary rejected and its code holds; otherwise the challenge stands. For a defended `Overstated`, use the score the code supports.
- A challenged ID with no answer → the challenge stands.

Note for the output each finding dropped because of a challenge (refuted, or rescored under 5) with the adversary's Why and Evidence line, and each challenged finding you keep with the reason it held.

Then for each remaining finding:
1. Open the cited `path:line` under `Root`, or the removed lines in `$WORK/diff.patch` for a `(removed)` citation. Confirm the quoted code is there and the trigger holds; drop the finding if the code doesn't prove it.
2. Re-score on the shared scale when the reviewer's score doesn't match the impact. Drop anything under 5.
3. Same root cause in two sections: keep it where the scope fits best, remove the other.
4. `Handoff` lines: if the target section doesn't already cover it and it verifies, add it there as a full finding. Remove every `Handoff` line from the output.
5. Trim to the format: Problem 1–4 sentences, Fix holds only the change (tests go in `Test`, arguments about other fixes are dropped), and nothing scored under 5 is mentioned.
6. Number each section's findings with its letter from 1 (`L1`, `S1`, `E1`, `C1`, `B1`), highest score first.

Add no findings of your own beyond verified handoffs.

## 8. Output

Print only this, nothing before or after:

```
PR #<n>: <title>        (or: Local uncommitted changes, <count> files)
Fix: <ID (score/10), highest score first | none> · Open PR comments: <n> · No findings: <reviewers>
Excluded: <files>       (only when any)
Unread: <links>         (only when any)
Not checked: <reviewer>: <what> (<reason>)       (only when any)

PR comments:
- [x] <author> (<path:line>): <ask>. Addressed at <path:line>.
- [ ] <author> (<path:line>): <ask>. <Open. | Open; <why, a few words>. | See <ID>.>
(or: PR comments: none)

---

<section>

---

<section>
```

- `Fix` example: `L1 (8/10), E1 (5/10)`. `Open PR comments` and `No findings` appear only when any; `No findings` names each reviewer with no finding and no `Refuted:` list.
- PR comments: one line each, `(<path:line>)` only for inline comments, the ask in a few words. No arguments; when a finding covers the ask, point to its ID.
- Sections: only reviewers with a finding or a `Refuted:` list, in the order Logic, Security, EdgeCase, Code, BigO, each starting with its `Persona:` line.

Inside a section:
- Each finding in the finding format, titled `<ID>. <title> (<score>/10)`.
- A kept finding that was challenged ends with `- Challenge: <adversary's claim> → held: <why, path:line>`, or `→ rescored <old>→<new>/10: <why>` when the score changed.
- After the last finding, when any were dropped because of a challenge, a `Refuted:` list (format below). A finding dropped as overstated starts its why with `Overstated → <n>/10:`. A refuted Handoff goes in the target section's list.
- A section whose findings were all dropped by challenges shows `No findings left after challenge.` followed by its `Refuted:` list.

```
Refuted:
- <title> (<original score>/10): <adversary's why> (<path:line>)
```
