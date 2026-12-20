---
name: pr-review-watch
description: After a PR is opened, a hook watches it for review comments and wakes the agent; commits and pushes follow the user’s standing permission
metadata:
  type: feedback
---

A global asyncRewake hook (`~/.claude/hooks/pr-watch.sh`, added 2026-12-16) watches a PR after `gh pr create`: it polls every 2 min, wakes the agent with new CodeRabbit and human comments, failing CI checks (lint, PHPStan, tests; once all checks finish) and merge conflicts, re-arms on each `git push`, only wakes for fixes when the PR's branch is checked out where the watch started, and stops at 2 human approvals with green CI and no conflict, PR closed/merged, 6 rounds, 30 min with nothing new, or session end.

**Why:** Edward wants review feedback handled without babysitting the PR.

**How to apply:**
- When woken, follow the user’s standing permission for PR-watch commits and pushes. Ask first unless that permission is recorded. Only the files changed for the comments, no `git add -A`, no Co-Authored-By trailer.
- Check each comment against the code; push back on wrong ones rather than applying them.
- Merge conflicts: verify the exact base repository/ref, fetch and merge that commit into the PR branch (never rebase, force push is blocked), resolve, test, push; a logic conflict I can't resolve with confidence: git merge --abort and tell Edward. Follow the same standing permission for merge commits and pushes.
- End every round with a one-line-per-item summary for Edward (fixed + SHA, or not fixed + why, with human draft replies).
- Failing checks: fix only what this PR caused; re-run a flaky one once; leave failures that also happen on master and tell Edward.
- Bot threads: fix, reply, resolve; not worth fixing: reply with the reason and resolve. Human threads: fix code only, never post or resolve; draft the reply for Edward with the SHA (see [[pr-default-reviewers]], [[write-as-me]]).
- No push in a round: `bash ~/.claude/hooks/pr-watch.sh rearm <url>`. Watch a PR by hand: `start <url>`; `stop`, `status`, `peek` also exist.
- The agent owns remediation. Verify, fix or reject findings and ask Edward for material unresolved decisions. On interruption inspect round files and `peek <url> --all`; notification history is not proof of completion. Never automatically edit PR title, description or Test Plan.
- Never mark ready, never merge.
