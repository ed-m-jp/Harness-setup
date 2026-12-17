---
name: pr-default-reviewers
description: The default-reviewer hook requests the configured GitHub reviewers for new PRs in the selected organization
metadata:
  type: feedback
---

The default-reviewer hook reads the organization from `PR_DEFAULT_REVIEWERS_OWNER` and the comma-separated GitHub logins from `PR_DEFAULT_REVIEWERS`.

- When both are configured, the hook requests those reviewers after `gh pr create` returns a matching PR URL. Expect them in `reviewRequests` and avoid duplicate requests.
- If the hook reports a failure, check the current review requests and use the configured logins to retry when authorized.
- Related: [[QA before every PR]], [[Write drafts as Edward]].
