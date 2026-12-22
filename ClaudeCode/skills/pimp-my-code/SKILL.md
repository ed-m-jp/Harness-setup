---
name: pimp-my-code
description: Autonomous task-to-draft-PR delivery for clear, low-risk implementation tasks. User invocation authorizes scoped draft delivery; delegated runs inherit caller authority.
argument-hint: '[ticket or task]'
---

# Pimp My Code

## Goal

Deliver the requested Light task autonomously from requirements to a verified draft PR when invoked by the user for implementation or delegated with delivery authority, unless the user limits delivery. Establish the global objective/context requirements from the task, ticket, code and conversation. Confirm Light eligibility and inspect working tree/index; preserve unrelated changes.

Inherit authorized scope and gates without repeated approval. Automatic skill selection alone grants no authority; planning/assessment stays read-only. Success requires evidence of acceptance criteria, required review and QA passed, and a verified draft PR link via create-pr. If only implementation is authorized, finish at the verified diff. Never weaken the exit condition.

## Required gates

Choose the implementation method using workflow and testing. Keep the change scoped; inspect results. Apply review and QA as needed; both are mandatory before PR delivery.

- For review, invoke harness:pull-request-review in local-diff mode with intended scope and comparison baseline, including new files. No PR required. Review is read-only; caller owns fixes. Require harness:pull-request-review to dispatch a fresh independent reviewer subagent through the native Agent tool for local implementation, including subsequent corrections. Pass the intended scope, baseline and acceptance criteria without self-review conclusions; verify that independent review actually completed. A BLOCKED or FAIL review is not a passed gate.
- Invoke harness:qa-planner in delegated mode for required behaviour-driven QA, including before PR delivery. Supply task, diff, acceptance criteria, affected consumers, known non-production target, deployment, auth and permitted actions. Backend changes affecting user-facing flows require browser regression; reuse valid evidence under the shared QA contract. Reuse known context; no redundant plan approval, ticket or PR required. Use authorized devsync via the planner or its scoped handoff when needed; verify successful deployment and respect shared-write approval. Require fresh independent QA coverage. Inspect actual current evidence; missing, stale, blocked or inconclusive required evidence is not a pass. Follow global QA policy and the reconciled local ~/.claude/memory/feedback_qa_before_pr.md.
- Correct confirmed in-scope defects and rerun affected tests, review and QA. At most three correction rounds total after initial implementation (or lower user limit); each requires new evidence or a justified hypothesis. After two failures on the same premise, challenge it before retrying. No speculative or out-of-scope fixes.
- For authorized delivery after all gates pass, invoke actual harness:create-pr with scoped files, task references, base and current QA evidence. Its preflight, branch guard and mandatory inputs apply. Stop before committing unrelated staged changes or mixed unisolated edits; never stash, reset or discard user work. Verify returned PR link and draft state; existing PR-watch handles monitoring under standing permission. Report if monitoring cannot be confirmed.

## Stop

Stop on success or user request. Report actual state, evidence and next action if requirements remain materially unclear, work ceases to be Light, scope/risk expands, permissions/infrastructure block progress or correction budget runs out. If Plan Mode or another permission prevents implementation or delivery, request user-controlled mode change. Recommend Standard or Deep for non-Light work without expanding authority.

No PR with unmet required gates; no fabricated evidence, unauthorized external posts, ready-for-review or merge.
