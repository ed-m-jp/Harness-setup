---
name: pimp-my-code
description: Adaptive engineering delivery from task or approved plan to verified changes or scoped draft PRs. User invocation authorizes scoped delivery; delegated runs inherit explicit authority.
argument-hint: '[ticket, task, approved plan or selected step]'
---

# Pimp My Code

Own the authorized objective through implementation, verification and delivery. Follow global authority and execution depth. Inspect the task, relevant code, working tree/index and acceptance criteria; preserve unrelated work. Automatic selection or an embedded plan is not a permission grant. Explicit step/implementation-only scope stops at its verified diff unless a complete delivery unit is authorized.

## Route

- Existing approved plan: check current applicability, prerequisites, scope and verifiable outcomes; reuse it without interview-planner or another approval. Ask only material unresolved questions; pause for material changes requiring approval.
- Otherwise, follow global Light/Standard/Deep policy: direct Light execution; compact Standard plan; Deep uses harness:interview-planner and obtains approval before implementation. Honor plan-only requests and reclassify if risk or complexity changes.
- Execute through harness:workflow and testing. Verify meaningful steps before dependent work; keep the same objective and approved boundaries. Use harness:who-should-it-be for model choices and justified delegation. Parallelize independent work when beneficial; prefer current context and reuse valid findings. For multi-PR coordination, independent phased workstreams or delegated pimp-my-code, read [coordination](grimoire/coordination.md) at `${CLAUDE_PLUGIN_ROOT}/skills/pimp-my-code/grimoire/coordination.md` only when needed.

## Verify and deliver

An intermediate step needs proportional verification, not its own PR pipeline. For each delivery unit, apply all required checks to the intended content, including new files, and its comparison base. Both independent review and independent QA must pass before PR delivery.

- Invoke harness:pull-request-review in local-diff mode. Supply scope, base and acceptance criteria, not implementer's conclusions. Require fresh independent native Agent review of self-authored or unknown-authorship implementation, including corrections, with risk-based coverage and conditional adversarial review as defined there. Inspect actual results; FAIL/BLOCKED is not PASS.
- Invoke harness:qa-planner in delegated mode with task, diff, expectations, consumers, known non-production target, deployment, auth and permitted actions. Require fresh independent QA coverage, including headed browser regression when backend changes affect user-facing behaviour. Use authorized devsync as needed and verify deployment; respect shared-write approval. Inspect evidence under its contract and local QA policy; missing/stale/inconclusive evidence is not PASS.
- Reuse current valid evidence only for matching scope, content/base, deployment and coverage; refresh affected checks after corrections or integration. Correct confirmed in-scope defects: at most three correction rounds per independently deliverable PR (or implementation-only unit), or lower caller limit, shared across agents and handoffs. Each retry needs evidence or a justified hypothesis; challenge the premise after two failures on it. No speculative fixes or budget resets.
- For authorized draft delivery invoke actual harness:create-pr with intended files, task references, base and current review/QA evidence. Its preflight, branch guard and scope rules apply. Never stash, reset or discard unrelated work. Verify actual draft and PR link; report unconfirmed PR-watch monitoring separately. For implementation-only work, satisfy scoped acceptance criteria and applicable required verification, then return the verified diff without Git delivery.

## Stop

Continue authorized steps until the requested outcome or a genuine gate. Stop for user request, material unresolved decisions, scope/risk expansion needing approval, unavailable permissions/infrastructure, required evidence failure that cannot be corrected, or exhausted budget. If a human merge or separate checkout is required, report the dependency and resume only when verified and authorized. If context is insufficient, report a concise continuation state (scope, approvals, revision, evidence, remaining correction budget, next step); offer the manual handoff skill. No fabricated evidence, unauthorized posts, ready-for-review or merge.
