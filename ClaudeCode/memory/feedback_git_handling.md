---
name: Git handling is the user's responsibility
description: Work in the current branch; avoid unsolicited Git workflow suggestions. Authorization is defined in CLAUDE.md.
metadata:
  type: feedback
---

Edward wants ordinary changes in the current working tree, not branch-management discussions. Don't ask which branch to use or offer unsolicited branch creation, checkout, stash, cherry-pick or rebase. If the current tree lacks a required file or genuinely blocks work, report the blocker instead of proposing Git remedies. Don't silently switch branches.

Follow global CLAUDE.md for scoped Git authority, /harness:create-pr for authorized draft delivery (required by the branch/PR guard), and recorded standing permission for PR-watch. Preserve unrelated Git operations for the user.

**Why:** Edward previously reverted unwanted Git handling and explicitly requested work in the current branch without repeated branch questions.
