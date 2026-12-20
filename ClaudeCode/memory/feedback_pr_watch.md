---
name: pr-review-watch
description: After a PR is opened, a hook watches it for review comments and wakes the agent; commits and pushes follow the user’s standing permission
metadata:
  type: feedback
---

A global asyncRewake hook (`~/.claude/hooks/pr-watch.sh`, added 2026-12-16) watches a PR after `gh pr create`: it polls every 2 min, wakes the agent with new CodeRabbit and human comments, failing CI checks (lint, PHPStan, tests; once all checks finish) and merge conflicts, re-arms after explicit round acknowledgement or an ordinary push with no pending round, only wakes for fixes when the exact PR head commit and push repository match the checkout, and stops at 2 human approvals with green CI and no conflict, PR closed/merged, 6 rounds, 30 min with nothing new, or session end.

**Why:** Edward wants review feedback handled without babysitting the PR.

**How to apply:**
- When woken, follow the user’s standing permission for PR-watch commits and pushes. Ask first unless that permission is recorded. Only the files changed for the comments, no `git add -A`, no Co-Authored-By trailer.
- Check each comment against the code; push back on wrong ones rather than applying them.
- Merge conflicts: verify the actual base repository and ref, fetch that exact ref and merge the fetched commit into the PR branch (never rebase, force push is blocked), resolve, test, push; a logic conflict I can't resolve with confidence: git merge --abort and tell Edward. Follow the same standing permission for merge commits and pushes.
- End every round with a one-line-per-item summary for Edward (fixed + SHA, or not fixed + why, with human draft replies).
- Failing checks: fix only what this PR caused; re-run a flaky one once; leave failures that also happen on master and tell Edward.
- Bot threads: fix, reply, resolve; not worth fixing: reply with the reason and resolve. Human threads: fix code only, never post or resolve; draft the reply for Edward with the SHA (see [[pr-default-reviewers]], [[write-as-me]]).
- Only the receiving main session owns the round claim. Check `claim <url> <round> <claim>` before remediation mutations or delegation; use the verified explicit push remote and destination ref. Reconcile existing replies, resolved threads, commits and CI attempts before repeating actions; stop if outcomes are uncertain. After every item has a verified or reported disposition, `bash ~/.claude/hooks/pr-watch.sh ack <url> <round> <claim>` re-arms monitoring. A push does not acknowledge feedback. Pending rounds require operator-confirmed `rearm <url> --previous-handler-stopped` after the previous handler and its workers stop. Never acknowledge on delivery alone. Session resume creates a fresh lifecycle; old claims remain invalid and pending rounds still require confirmed recovery.
- Never automatically edit the PR title, description or Test Plan. Give Edward a concise correction summary instead; only edit the PR description when explicitly requested.
- Never mark ready, never merge.
