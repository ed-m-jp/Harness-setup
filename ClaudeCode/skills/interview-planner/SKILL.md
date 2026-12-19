---
name: interview-planner
description: Investigate requirements and produce evidence-driven plans with checkable completion gates. Use for Deep tasks or requested plans and requirements interviews.
---

# Interview Planner

## Boundaries

Follow the global execution-depth, authorization and delegation policy. Plan Mode is optional; respect active permissions without switching modes or bypassing restrictions.

Own the plan, not the implementation. No production source edits, branches, commits or PRs. Only run separately authorized, permitted isolated experiments. Deep plans require approval before implementation outside this skill.

## 1. Establish requirements and goal

Read the task, ticket, relevant docs, existing plans and conversation. Establish the intended outcome, acceptance criteria, constraints and exclusions.

Define a checkable overall completion condition: what must be true and what evidence will prove it. Include required acceptance criteria and verification gates. Refine it as investigation resolves uncertainty; never silently weaken it to declare success.

## 2. Investigate and resolve uncertainty

Trace relevant code, callers, contracts, tests, conventions and dependencies. Identify affected surfaces, reusable patterns, risks and validation paths. Separate verified facts from assumptions. Delegate only when independent investigation or specialist expertise materially improves the plan. Prefer direct investigation otherwise.

Resolve technical questions from existing evidence before asking. For consequential unknowns, design the smallest experiment. Run it only with separate authorization and permission, in scratch space outside production source, with safe inputs and no production side effects. Record results, limitations and conclusions; otherwise propose it and mark the decision unverified. Never ship prototype code as-is.

Ask only about unresolved material requirements, product decisions, preferences or authorization. Use compact AskUserQuestion batches when available, otherwise ask directly. Skip the interview when requirements are clear; investigate repo details yourself.

Stop investigating once sufficient evidence supports the approach, material uncertainties are resolved or explicitly flagged, and completion criteria are verifiable.

## 3. Choose an approach and depth

Recommend the simplest maintainable approach consistent with existing architecture. Compare alternatives only for consequential trade-offs in correctness, maintenance, performance, cost or reversibility. Explain the choice with evidence.

Follow global Light / Standard / Deep policy, not file-count thresholds:

- Light: brief outline when requested.
- Standard: objective, affected surfaces, sequence, risks and verification.
- Deep: architecture, dependencies, verifiable phases, failure modes, rollout and rollback.

Increase depth for material auth, payment, permission, migration, deletion, concurrency, infrastructure or public-contract risks.

## 4. Plan verifiable phases

Use meaningful phases for medium-to-large changes. Each contributes to the overall completion condition. Specify:

- Objective, expected outcome and implementation steps.
- Prerequisites, dependencies and expected write scope (files/modules).
- Observable acceptance criteria, verification commands/scenarios and pass conditions.
- Completion gate: required evidence and conditions to proceed.
- Relevant risks and rollback.

Expected write scopes guide execution, not rigid allowlists. Flag overlapping parallel writes; coordinate or sequence them. Allow justified adjustments within approved scope; escalate material expansion.

Split into PRs only when it improves reviewability, verification, safe delivery or rollback. Multiple phases may share a PR. Identify PR IDs, phase mapping, landing order, branch dependencies, independent work and integration requirements. Keep intermediate states safe, compatible and independently verifiable.

## 5. Plan verification

Choose relevant unit, feature, integration, negative and failure checks; live API, browser, job or CLI scenarios with observable pass conditions; security, migration and compatibility checks as applicable.

For material performance risks, specify metric, pre-change baseline, probe and failure threshold. Apply QA-before-PR to each PR. State unavailable checks and evidence gaps; planned checks are not passed checks.

## 6. Deliver and stop

Use the permitted plan file mechanism or an explicitly authorized artifact; otherwise present the plan in chat. Do not write repo files just to persist it.

Include the overall completion condition, recommended approach, phases, dependencies, acceptance criteria, verification gates, unresolved risks and unproven assumptions. For multiple PRs, include landing sequence and human review/merge gates.

Keep the plan proportional. Stop after delivery; refine on request, never transition directly to implementation.
