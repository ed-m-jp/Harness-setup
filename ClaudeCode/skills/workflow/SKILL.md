---
name: workflow
description: Execute scoped engineering changes and approved plans with observable completion criteria.
---

# Engineering Workflow

Use the global objective/context requirements and execution depth. Reuse valid plans. harness:interview-planner owns new Deep plans; harness:pimp-my-code coordinates adaptive delivery; harness:create-pr owns PR operations.

## Execution

Enforce self-documenting code in direct and delegated implementation.

Investigate relevant code, callers, data flow, state ownership, contracts, dependencies and tests before changes. Prefer the smallest justified change; preserve unrelated work, remove task-introduced temporary scaffolding using permitted operations.

For bugs, reproduce on the affected surface and capture a failing regression test when practical. Test hypotheses, fix the root cause, remove disproven changes and verify the original failure. If reproduction is unavailable, explain why; distinguish suspected from confirmed causes. After two failed fixes on the same premise, test the premise directly and revise using evidence. Respect correction budgets.

For phased work, complete prerequisites and verify each phase before dependent work. Keep intermediate states safe, compatible and independently verifiable. Parallelize only valuable independent work; coordinate or isolate overlapping writes/shared mutable state. Record material deviations; escalate scope or risk expansion.

## Completion

Inspect the final diff and verify observable acceptance criteria with relevant success, failure and regression checks. Use actual affected-surface verification where required; compilation, unrelated tests and agent self-reports alone are insufficient. For material performance risks, use the planned baseline, metric, probe and threshold. Record exact checks/results/evidence, including gaps; stop when sufficient.

Distinguish implemented, verified, and draft-PR-delivered states. Report incomplete/blocked gates honestly. Required QA and evidence precede authorized PR delivery through harness:create-pr. Follow multi-PR dependencies, branch strategy and landing order; each PR needs its own evidence and human merge gate. Report observed CI only. Document relevant rollout, migration, config and rollback considerations.
