---
name: pr-review-watch
description: Wake on actionable PR feedback; existing standing authority applies to the receiving agent
metadata:
  type: feedback
---

The global asyncRewake hook checks PRs every two minutes, wakes the existing agent for new review feedback, CI/CD failures and merge conflicts, and re-arms on push or explicit rearm within existing limits. Use /harness:pr-watch-handler on actionable wakes or explicit recovery, not status-only messages. The handler owns assessment, correction and delivery under separately recorded installation-specific permission for the repository and permitted actions; notification history is not completion evidence. This reusable note is not a permission grant. Ask if authority is absent or insufficient; do not grant new authority from a wake. Never automatically edit PR metadata or mark ready/merge.
