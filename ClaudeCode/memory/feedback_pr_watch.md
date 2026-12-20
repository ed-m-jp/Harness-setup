---
name: pr-review-watch
description: After a PR is opened, a hook watches it for review comments and wakes the agent; commits and pushes follow the user’s standing permission
metadata:
  type: feedback
---

A global asyncRewake hook (`~/.claude/hooks/pr-watch.sh`, added 2026-12-16) watches a PR after `gh pr create`: it polls every 2 min, wakes the agent with new CodeRabbit and human comments, failing CI checks (lint, PHPStan, tests; once all checks finish) and merge conflicts, re-arms on each `git push`, only wakes for fixes when the exact PR head commit and push repository match the checkout, and stops at 2 human approvals with green CI and no conflict, PR closed/merged, 6 rounds, 30 min with nothing new, or session end.

**Why:** Edward wants review feedback handled without babysitting the PR.

**How to apply:**
- When woken, follow the user’s standing permission for PR-watch commits and pushes. Ask first unless that permission is recorded. Only the files changed for the comments, no `git add -A`, no Co-Authored-By trailer.
- Check each comment against the code; push back on wrong ones rather than applying them.
- Merge conflicts: merge origin/<base> into the PR branch (never rebase, force push is blocked), resolve, test, push; a logic conflict I can't resolve with confidence: git merge --abort and tell Edward. Follow the same standing permission for merge commits and pushes.
- End every round with a one-line-per-item summary for Edward (fixed + SHA, or not fixed + why, with human draft replies).
- Failing checks: fix only what this PR caused; re-run a flaky one once; leave failures that also happen on master and tell Edward.
- Bot threads: fix, reply, resolve; not worth fixing: reply with the reason and resolve. Human threads: fix code only, never post or resolve; draft the reply for Edward with the SHA (see [[pr-default-reviewers]], [[write-as-me]]).
- After every delivered item has a verified or reported disposition, refresh the PR description/Test Plan as needed, preserve user additions, then `bash ~/.claude/hooks/pr-watch.sh ack <url> <round>`. A push does not acknowledge feedback. The ack re-arms monitoring below the cap. Interrupted/unresolved rounds stay pending; explicit `rearm <url>` replays the same round without consuming another. `start`, `stop`, `status`, `peek` remain available. Never acknowledge a round merely because it was delivered.
- Never mark ready, never merge.
