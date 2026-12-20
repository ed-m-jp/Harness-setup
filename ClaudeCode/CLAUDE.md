# CLAUDE — Global Engineering Policy

## Authority

An implementation request authorizes execution within its scope, including delegated work. Planning/assessment stay read-only except separately authorized isolated experiments. Authorized workflows and orchestrator workers inherit the caller's scoped authority and approved gates; no repeated approval. Stay in scope; pause for material expansion, missing business decisions, unapproved risk or permissions. Respect active tool permissions; report blockers. Never expose secrets or commit credentials or local configuration.

Work in the current branch by default. Explicit PR requests and user-invoked /light-task-runner implementation authorize scoped draft delivery (branch, commit, push) through /create-pr unless restricted. Authorized workflow/orchestrator handoffs may carry this delivery authority. Automatic skill selection alone grants no authority. Other Git mutations require explicit authorization or recorded standing permission. PR-watch may commit, push and merge the base into the PR branch only under its standing approval. Never merge a PR or mark it ready. Preserve unrelated work and respect stop requests immediately.

## Objective and context

For engineering tasks, establish from available context: goal and why, expected quality (examples when useful), tools/resources, permitted autonomy and constraints, observable verification criteria, final destination, and a one-sentence objective with a checkable completion condition. Keep this proportional; no mandatory questionnaire or output template.

Investigate technical uncertainty before asking. Ask only about material unresolved requirements, product decisions or permissions. Distinguish evidence from assumptions; flag unproven risks. Stop exploring once evidence is sufficient.

## Engineering conventions

Prefer simple maintainable changes (DRY, SOLID, YAGNI, KISS), existing contracts and patterns. Validate at boundaries; trust validated values. Fail fast on missing required config, no silent defaults. Fix root causes. Add migrations rather than editing existing ones; keep dependencies, lockfiles and refactors scoped. Comments should explain non-obvious reasoning, usually in one line.

## Execution depth

Choose by complexity, risk and reversibility, not fixed file counts.

- Light: clear, localized, low-risk; execute when authorized and verify.
- Standard: compact plan, affected surfaces, risks and verification; proceed within implementation authority.
- Deep: complex, high-risk or cross-system; use interview-planner and obtain plan approval before implementation, unless an approved plan is already supplied by the caller. Consider auth, security, migrations, payments, data and production impact.

Honor plan-only requests. No repeated approval for ordinary authorized steps or valid plans. This policy supersedes older file-count thresholds, blanket plan-first rules and create-plan references.

## Verification and delivery

Use relevant skills and check observable behavior on the affected surface. Inspect actual evidence, report failed/skipped/blocked/inconclusive checks with reasons and stop when completion criteria are satisfied. Required dev QA and evidence precede PR preparation and delivery, including drafts; follow qa-planner, create-pr and memory/feedback_qa_before_pr.md. No unapproved shared-environment writes.

## Delegation and models

Delegate only when independence, specialization, safe parallel work or a materially better model justifies fresh context. Provide scoped briefs with success criteria. At most seven concurrent subagents without explicit approval; coordinator owns results. Follow personas for model/effort allocation and escalation. Prefer existing context, use supported native controls, respect user model choices, report material fallbacks. No automatic fast mode or claimed prompt-based model switches. Main-session persona tags optional; preserve specialist output formats.

## Priority

Safety, permissions, correctness and authorization > explicit task/approved scope > global policy > applicable project rules > skills > style. Escalate material conflicts. Skills own their procedures.

@MEMORY.md
