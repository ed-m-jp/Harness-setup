---
name: pr-default-reviewers
description: Configured default reviewers apply to new PRs only when the user did not specify reviewers.
metadata:
  type: feedback
---

For new PRs, create-pr resolves the exact reviewer list before Git mutations using pr-delivery-preflight.py. Explicit choices (including none) override defaults. Defaults come from PR_DEFAULT_REVIEWERS_OWNER and PR_DEFAULT_REVIEWERS for the matching GitHub organization. No post-create reviewer hook. Verify requests after creation; preserve existing draft reviewers unless an authorized change is requested.

Related: [[QA before every PR]], [[Write drafts as Edward]].
