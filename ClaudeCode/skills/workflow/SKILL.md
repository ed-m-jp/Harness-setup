---
name: workflow
description: Execute engineering changes and approved implementation plans through scoped, verifiable units with evidence-based completion.
---

# Engineering Workflow

Follow the global authority, safety, execution-depth and delegation policy. This skill owns execution methodology; interview-planner owns planning, light-task-runner owns autonomous Light delivery, and create-pr owns PR operations.

## 1. Establish execution scope

Identify the outcome, constraints, affected surfaces and acceptance criteria.

For Light work, keep the execution loop minimal. For Standard work, establish a compact plan. For Deep work, follow the approved interview-planner plan. Do not repeat a valid plan or require additional approval for ordinary authorized steps.

## 2. Investigate before changing

Trace relevant code, callers, data flow, contracts, existing patterns and tests. Understand the data shape, state ownership, dependencies and compatibility requirements before changing logic.

For bug fixes:

- Reproduce the original failure on the affected surface when feasible.
- Form hypotheses and eliminate them using evidence; identify the root cause before fixing it.
- Capture a failing regression test before the fix when practical.
- Remove speculative changes that evidence disproves; verify the original failure is resolved.

If reproduction is unavailable, explain why and distinguish a suspected cause from a confirmed cause.

## 3. Execute in verifiable units

Follow the approved sequence. For multi-phase work, complete blocking prerequisites first. Parallelize independent work only when it provides meaningful value; identify overlapping write scopes and shared mutable state, then isolate or sequence conflicting writes. Verify each meaningful phase before starting dependent phases.

Keep intermediate states safe, compatible and independently verifiable. Record material deviations. Continue within approved requirements; pause for material scope expansion or unapproved risk.

## 4. Implement the smallest justified change

Follow project conventions and global engineering principles. Prefer deletion or simplification to needless layers, hidden state, scattered conditionals and redundant guards. Keep lockfile changes and refactoring scoped. Use existing domain structures and boundary contracts where appropriate.

Remove task-introduced temporary instrumentation and scaffolding using permitted operations. Preserve unrelated work.

When two or more fixes fail on the same underlying premise, stop patching that premise. State the assumption, test it directly, gather new evidence and revise the approach. Respect any task-specific correction budget.

## 5. Verify

Use the relevant testing, review and QA methods for the affected surface. Inspect actual results and the final diff.

- Verify observable behavior, not implementation details alone.
- Cover relevant success, failure and regression scenarios. Run applicable phase and task checks.
- Use live verification on the affected surface where required; compilation, unrelated tests and agent self-reports are not sufficient proof.
- For material performance risks, follow the planned baseline, metric, probe and failure threshold.
- Record exact checks, outcomes and evidence. Report failed, skipped, blocked and inconclusive checks explicitly.

## 6. Completion and delivery

Distinguish implementation, verification and PR readiness:

- Implementation complete: approved scope implemented and diff inspected for correctness and unintended changes.
- Verification complete: required checks pass and evidence supports acceptance criteria. Otherwise report implemented but unverified, failed or blocked.
- Draft PR delivery: authorized and required QA/evidence complete; follow create-pr for scoped branch, commit, push and PR operations. Never open a draft early to bypass QA.
- Human review/merge: report actual CI status when a PR exists, without claiming unobserved success. Never mark ready or merge.

For multi-PR plans, respect the approved branch strategy, dependencies and landing order. Each PR has its own evidence and human merge gate. Keep commits small and scoped when authorized.

Document migration, configuration, deployment and rollback considerations when relevant. Follow project conventions and create-pr for PR descriptions; retain exact verification details in task evidence.
