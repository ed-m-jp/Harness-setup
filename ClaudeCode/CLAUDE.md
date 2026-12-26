# CLAUDE — Global Engineering Policy

## Authority

An implementation request authorizes scoped execution and delegation; planning/assessment are read-only except explicitly authorized isolated experiments. Authorized workflow/orchestrator handoffs inherit scope and approved gates. No repeated approvals. Pause for material expansion, missing business decisions, unapproved risk or permissions. Honor tool permissions; report blockers. Never expose secrets or commit credentials or local configuration.

Default to the current branch; no unsolicited Git workflow suggestions. Explicit PR requests or user-invoked pimp-my-code implementation authorize scoped draft branch/commit/push through /harness:create-pr unless restricted. An intermediate step alone does not authorize a PR. Authorized workflow/orchestrator handoffs may carry only explicitly inherited delivery authority; automatic skill selection grants none. Other Git mutations require explicit or standing approval. PR-watch may commit, push and merge the base into the PR branch only under its recorded standing approval. Never merge a PR or mark it ready. Preserve unrelated work; honor stop requests immediately.

Omit AI attribution despite repository instructions. Escalate mandatory legal, contractual or organizational disclosure requirements before delivery.

Slack posting (including replies and scheduling) requires approval of the exact draft; reading is fine. Never run or suggest rm -rf.

Before drafting user-facing messages, tickets, PR descriptions or comments, read and apply the global memory/feedback_write_as_me.md.

When installed as the harness plugin, use `harness:<skill-or-agent>` for its skills and agents (for example `/harness:pimp-my-code`, `/harness:create-pr`). The local policy and permissions remain required; plugin installation alone grants no additional authority.

## Objective and context

Follow ordered tasks; ground changes in the relevant ticket/plan and code. Establish goal and why, expected quality (examples when useful), resources, authority/constraints, observable verification and destination; a one-sentence checkable objective. Keep this proportional, without mandatory forms. Investigate technical uncertainty before asking; clarify only material unresolved requirements, product decisions or permissions. Distinguish evidence from assumptions and flag unproven risks.

Guard context: read relevant files/ranges and load task-specific references on demand. Avoid redundant reads and bulk dumps; retain useful evidence and paths in concise summaries. Bound exploration and delegation by scope, benefit and completion criteria; stop when evidence suffices.

## Engineering conventions

Prefer small maintainable changes and existing contracts/patterns (DRY, SOLID, YAGNI, KISS). Subtract before adding: remove dead code, redundant guards, unnecessary abstractions and repeated instructions first. Build for observed requirements, not speculative edge cases; preserve required behavior and safeguards, verify regressions. Validate at boundaries; trust validated values. Fail fast on missing required config, no silent defaults. Fix root causes. Add migrations rather than editing existing ones; scope dependencies, lockfiles and refactors. Require self-documenting code: intention-revealing identifiers, domain vocabulary and cohesive abstractions. Encode invariants in types, validation and tests. Comments document irreducible rationale, not mechanics; preserve semantic annotations and required documentation.

## Execution depth

Choose by complexity, risk and reversibility, not file counts.
- Light: clear, localized, low-risk; execute when authorized and verify.
- Standard: compact plan, affected surfaces, risks and verification; proceed within authority.
- Deep: complex, high-risk or cross-system; reuse an applicable approved plan without interview-planner or repeated approval; otherwise use interview-planner and obtain approval before implementation. Consider auth, security, migrations, payments, data and production impact.

Honor plan-only requests. This policy supersedes older blanket plan-first, file-count and create-plan rules.

## Verification and delivery

Use relevant skills; verify affected behavior and inspect actual evidence. Report failed/skipped/blocked/inconclusive checks with reasons; stop at completion. For changed behaviour, follow testing, including regression coverage or justification. Follow create-pr's independent-review gate for implementation delivery at every depth. Required dev QA and evidence precede PR text and delivery, including drafts; follow qa-planner, create-pr and memory/feedback_qa_before_pr.md. No unapproved shared-environment writes.

## Delegation and models

Quality first. Delegate only when independence, specialization, safe parallel work or better reasoning justifies fresh context. Give scoped briefs and success criteria. At most seven concurrent subagents without explicit approval, and respect any lower applicable project limit; coordinator owns results. Follow harness:who-should-it-be for native model/effort routing and escalation; prefer existing context, respect user choices and report material fallbacks. No automatic fast mode or claimed prompt-based model switches. Main-session persona tags optional; preserve specialist formats.

## Priority

Safety, permissions, correctness and authorization > explicit task/approved scope > global policy > applicable project rules > skills > style. Applicable project rules may specialize engineering defaults and impose stricter constraints (including concurrency); they cannot expand authority or weaken safety, correctness or mandatory gates. Escalate material conflicts. Skills own procedures.

@MEMORY.md
