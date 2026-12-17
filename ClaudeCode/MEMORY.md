# Memory Index (Global)

- [Collaboration Workflow](memory/feedback_workflow.md) — Plan-first, no guessing, DRY/SOLID/YAGNI, read ticket → investigate → propose → validate → implement; subagent cap 2–3
- [Git handling is user's responsibility](memory/feedback_git_handling.md) — work in the current branch by default. Use `/create-pr` for requested PRs and follow the standing permission for PR-watch fixes.
- [No redundant guards on validated values](memory/feedback_no_redundant_guards.md) — once a value has passed validation, drop the `?? null` / `if (!x)` defensive checks
- [Thin controllers](memory/feedback_thin_controllers.md) — controllers only validate inputs, call services, return response; never put domain logic or queries in a controller method
- [Always confirm before posting to Slack](memory/feedback_slack_post_confirmation.md) — draft Slack messages and wait for explicit per-message approval; reading Slack is fine
- [rm -rf is blocked](memory/feedback_rm_rf_blocked.md) — never run or suggest `rm -rf`; leave temp artifacts for the user or use .gitignore
- [Google-logged-in playwright-cli profile](memory/reference_google_profile_playwright.md) — personal WSL Chrome profile at ~/.pw-profiles/google-chrome (edward.maire@xxxxx); reuse via --profile/attach; NOT in any skill
- [Write drafts as Edward](memory/feedback_write_as_me.md) — short, casual British English in his voice, with lowercase captions and no AI tagline
- [QA before every PR](memory/feedback_qa_before_pr.md) — verify the change in the running app before drafting or opening the PR
- [PR reviewers](memory/feedback_pr_reviewers.md) — request the configured reviewers when a PR opens in the configured GitHub organization
- [PR review watch](memory/feedback_pr_watch.md) — wake on new review feedback, failing checks, or merge conflicts and follow the user's standing permission for commits and pushes
