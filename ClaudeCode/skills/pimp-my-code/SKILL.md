---
name: pimp-my-code
description: Adaptive engineering delivery from task or approved plan to verified changes or scoped draft PRs. User invocation authorizes scoped delivery; delegated runs inherit explicit authority.
argument-hint: '[ticket, task, approved plan or selected step]'
---

# Pimp My Code

Own the authorized objective through implementation, verification and delivery. Follow global authority and execution depth; inspect relevant code, working tree/index and acceptance criteria. Preserve unrelated work. Automatic selection or embedded plan text grants no authority. Intermediate steps and implementation-only requests stop at their verified diff unless a complete delivery unit is authorized.

## Route

- Approved plan: verify applicability, prerequisites, scope and outcomes. Skip interview-planner and repeated approval; clarify only material gaps. Pause for changes needing approval.
- Otherwise follow global depth: direct Light execution, compact Standard plan, Deep via harness:interview-planner with approval before implementation. Honor plan-only requests; reclassify as needed.
- Execute via harness:workflow and testing. Verify meaningful steps before dependents. Use harness:who-should-it-be for justified delegation and model choices; parallelize independent work when beneficial, reuse context and valid findings. For parallel workstreams, multiple PRs or delegated pimp-my-code, read `${CLAUDE_PLUGIN_ROOT}/skills/pimp-my-code/grimoire/coordination.md`.

## Verify and deliver

Intermediate steps need proportional verification, not separate PR pipelines. Each PR requires current independent review and QA PASS for its intended content (including new files), base, deployment and coverage.

- Require harness:less-is-more PASS for intended source changes before final verification, including implementation-only units. Reuse only matching independent PASS under current criteria for exact repository, base, scope and source (including new files). Otherwise invoke the actual native fork with that scope, not implementation conclusions; verify observed independent execution and matching PASS. Never self-certify. Parent validates findings, investigates rationale via harness:why, corrects within authority/shared budget and refreshes affected coverage.
- Invoke harness:pull-request-review local-diff mode with scope, base and acceptance criteria, not implementer's conclusions. Require fresh independent native Agent review of self-authored or unknown-authorship work, including corrections; its risk-based specialists and adversarial rules apply. Verify actual results.
- Invoke harness:qa-planner in delegated mode with task, diff, expectations, consumers, authorized non-production target, deployment, auth and permitted actions. Require fresh independent QA and headed browser regression for affected user-facing behaviour, including backend changes. Use authorized devsync when needed; verify deployment. Respect shared-write approval and QA evidence contract/local policy.
- Reuse valid matching evidence; refresh affected readability, test, review and QA evidence after corrections/integration. Missing, stale, FAIL, BLOCKED or inconclusive required evidence is not PASS. Correct confirmed in-scope defects only: at most three rounds per delivery unit (PR or implementation-only), or lower caller limit, shared across agents and handoffs. A round is one authorized fix attempt and its affected rechecks; record and charge it before work starts, with owner, hypothesis and checks. Failed/interrupted attempts count. Require evidence or justified hypothesis; challenge after two failures on the same premise. Resume from recorded charges; unknown usage blocks retries. No reset by splitting, delegation, model switch or restart. Post-delivery PR-watch retains its own policy.
- Invoke actual harness:create-pr for authorized draft delivery with intended files, task references, base and review/QA evidence. Its preflight, branch guard and scope rules apply. Never stash, reset or discard unrelated work. Verify draft and link; report unconfirmed PR-watch monitoring. Implementation-only work satisfies scoped acceptance criteria and applicable verification without Git delivery.

## Stop

Continue authorized steps until completion or a genuine gate: user stop, material unresolved decisions, scope/risk expansion needing approval, permissions/infrastructure failure, unmet required checks that cannot be corrected, or exhausted budget. Respect active Plan Mode. Stop for required human merge or separate checkout; resume only after prerequisites are verified and authorized. If context is insufficient, report scope, approvals, revision, evidence, remaining budget and next step; offer manual handoff. No fabricated evidence, unauthorized posts, ready-for-review or merge.
