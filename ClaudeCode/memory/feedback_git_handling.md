---
name: Git handling is the user's responsibility
description: Work in the current branch by default; Git mutations follow the explicit delivery authorization and standing permissions in CLAUDE.md.
metadata:
  type: feedback
---

Outside the authorized delivery workflows in CLAUDE.md, never propose git branch operations (create branch, checkout, stash, cherry-pick, rebase, etc.). For ordinary code changes, edit the current working tree.

**Why:** the user said "who asked you to create the branch? I will do all the git myself and don't want this, when I ask something do it in the current branch." They were annoyed by repeated AskUserQuestion offers about branch handling.

**How to apply:**
- Don't ask "which branch should I work on" or offer git options in AskUserQuestion.
- Don't suggest `git stash`, `git checkout -b`, `git cherry-pick`, or branch-switching workflows.
- If a file's content depends on a different branch, just edit the current state of the file — trust the user has the right branch checked out.
- If you genuinely can't proceed (e.g. file doesn't exist), say so plainly and let the user resolve it; don't propose git remedies.
- Follow CLAUDE.md for Git authorization. An explicit PR request or explicit Light-task-runner invocation for implementation and delivery authorizes scoped draft delivery through `/create-pr`; automatic skill selection does not grant that authority.
- Use `/create-pr` for authorized PR delivery. The global `guard-branch-pr-create.sh` hook requires that skill for branch and PR creation. Preserve the user's control over unrelated Git operations.
- For a PR-watch wake-up, follow the standing permission described in [PR review watch](feedback_pr_watch.md) before committing, pushing, or merging the base branch.
