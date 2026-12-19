---
name: interview-planner
description: Investigate requirements, resolve uncertainty, and produce proportional, evidence-driven implementation plans with independently verifiable phases. Use for Deep tasks or when the user requests a plan or requirements interview.
---

# Interview Planner

## Boundaries

- Follow the global execution-depth, authorization and delegation policy.
- Claude Code Plan Mode is optional. Respect the active permission mode; do not switch modes or bypass restrictions to run this skill.
- Own the plan, not the implementation. Do not modify production source, create branches, commit or open PRs.
- Use isolated experiments only when separately authorized and supported by the active permission mode.
- Stop after delivering the plan. Implementation happens outside this skill with the required authorization; Deep plans require approval before implementation.

## 1. Establish requirements

Read the task, ticket, relevant documentation, existing plans and conversation context.

Identify the intended outcome, acceptance criteria, explicit constraints and out-of-scope work.

## 2. Investigate the system

Inspect relevant code, callers, contracts, tests, conventions and dependencies.

Determine affected surfaces, existing implementation patterns, reusable components, risks and validation paths.

Distinguish verified facts from assumptions. Use specialized subagents only when independent investigation or domain expertise materially improves the plan.

## 3. Resolve uncertainty

Investigate technical questions through source inspection, documentation and existing evidence before asking the user.

When a consequential technical decision remains unresolved, identify the smallest isolated experiment capable of resolving it. If authorized and permitted, run it in scratch space separate from production source, using safe inputs and no production side effects. Record the observed result, limitations and conclusion. If not authorized or permitted, propose the experiment and mark the decision unverified. Do not treat prototype code as production code.

Ask the user only about unresolved material requirements, product decisions, preferences or authorization. Use AskUserQuestion in compact batches when available; otherwise ask directly. Do not require an interview when requirements are clear. Do not ask for stack details, conventions or file references that repository investigation can resolve.

## 4. Select the approach

Prefer the simplest maintainable solution consistent with existing architecture.

Compare meaningful alternatives when the decision materially affects correctness, maintainability, performance, cost or reversibility. Explain trade-offs and recommend an approach grounded in evidence. Do not manufacture alternatives for straightforward decisions.

## 5. Calibrate planning depth

Follow the global Light / Standard / Deep policy; file count is not a threshold.

- **Light:** A short plan or implementation outline when requested.
- **Standard:** Objectives, affected surfaces, implementation sequence, risks, acceptance criteria and verification.
- **Deep:** Architecture, dependencies, independently verifiable phases, failure modes, verification, rollout and rollback considerations.

Increase depth for material risks involving auth, payments, permissions, migrations, data deletion, concurrency, shared infrastructure or public contracts.

Use multiple phases for medium-to-large changes when meaningful engineering milestones exist. Split work into multiple PRs when it improves reviewability, independent verification, safe delivery or rollback. Multiple phases can belong to one PR; do not split merely to increase the number of PRs.

## 6. Define implementation phases

For each meaningful phase, specify:

- Objective and expected outcome.
- Dependencies and prerequisites.
- Expected write scope (files or modules).
- Implementation steps.
- Observable acceptance criteria.
- Verification commands, scenarios and pass conditions.
- Risks and rollback considerations, where relevant.
- Completion gate: required evidence and conditions to proceed.

For multi-PR plans, include PR identifiers, landing order, branch dependencies, independent work and integration requirements. Identify which phases belong to each PR. Keep intermediate states safe, compatible and independently verifiable.

Expected write scopes are planning guidance, not rigid allowlists. Flag overlapping write scopes before parallel execution; sequence or coordinate conflicting work. Allow justified scope adjustments within approved requirements and escalate material expansion.

## 7. Define verification

Select checks appropriate to each affected surface and phase:

- Unit, feature and integration tests, including negative and failure scenarios.
- Live API, browser, job or command verification with observable pass conditions where relevant.
- Security, migration and compatibility checks when relevant.
- Performance verification when a material performance risk exists; define the metric, baseline to measure before changes, probe and failure threshold.

Explain material gaps or checks that cannot be performed. Plan verification for each PR according to the global QA-before-PR policy. Do not claim planned checks have already passed.

## 8. Deliver the plan

Use Claude Code's permitted plan file mechanism when available, or an explicitly authorized plan artifact; otherwise present the plan in the conversation. Do not write repository files merely to persist a plan.

Include the recommended approach, execution phases, acceptance criteria, dependencies, unresolved risks and what remains unproven. For multi-PR plans, summarize the landing sequence and human review and merge gates.

Keep the plan proportional to the task. Stop after presenting it. Refine it when requested; never transition directly into implementation from this skill.
