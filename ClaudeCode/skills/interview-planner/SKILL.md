---
name: interview-planner
description: Investigate requirements and produce evidence-driven plans with checkable completion gates. Use for Deep tasks or requested plans and requirements interviews.
---

# Interview Planner

Own the plan, not implementation. Follow global authority and depth; Plan Mode optional, active permissions apply. No production source edits, branches, commits or PRs. Deep plans require approval before implementation outside this skill.

## 1. Establish the goal

Use the global objective/context requirements. Read the task, ticket, docs, existing plans and conversation. Define a checkable overall completion condition covering required acceptance criteria and evidence. Refine with investigation; never silently weaken it.

## 2. Resolve uncertainty

Inspect relevant code, callers, contracts, tests, patterns, dependencies and affected surfaces. Separate verified facts from assumptions. Delegate only when independent investigation or specialist expertise materially improves the plan; prefer direct investigation otherwise.

For consequential technical unknowns, design the smallest experiment. Run only with separate authorization and permission, in scratch space outside production source, safe inputs and no production side effects. Record results, limitations and conclusions; otherwise propose it and mark unverified. Never ship prototype code as-is.

Ask only about material unresolved requirements, product decisions, preferences or authorization. Use compact AskUserQuestion batches when available; otherwise ask directly. Skip the interview when context suffices.

Stop investigating once sufficient evidence supports the approach, material uncertainties are resolved or explicitly flagged, and completion criteria are verifiable.

## 3. Choose approach and depth

Recommend the simplest maintainable approach consistent with existing architecture. Compare alternatives only for consequential correctness, maintenance, performance, cost or reversibility trade-offs; explain the choice with evidence.

Follow global Light/Standard/Deep policy. Light: brief outline if requested. Standard: affected surfaces, sequence, risks and verification. Deep: architecture, dependencies, verifiable phases, failure modes, rollout and rollback. Increase depth for material auth, payment, permission, migration, deletion, concurrency, infrastructure or public-contract risks.

## 4. Plan phases and verification

Use meaningful phases for medium-to-large work; each contributes to the overall completion condition. For each specify objective/outcome, implementation steps, prerequisites/dependencies, expected write scope, observable acceptance criteria, verification commands/scenarios and pass conditions, completion gate/evidence, relevant risks and rollback.

Expected write scope guides execution, not rigid allowlists; flag overlapping parallel writes and coordinate or sequence them. Allow justified adjustments within approved scope; escalate expansion.

Split PRs only for better reviewability, verification, safe delivery or rollback. Multiple phases may share one PR. Identify PR IDs, phase mapping, landing order, branch dependencies, independent work and integration requirements; keep intermediate states safe, compatible and independently verifiable.

Choose relevant unit, feature, integration, negative/failure and live API/browser/job/CLI checks; security, migration and compatibility checks as applicable. For material performance risks, define metric, pre-change baseline, probe and failure threshold. Apply QA-before-PR to each PR. State evidence gaps; planned checks are not passed checks.

## 5. Deliver and stop

Use permitted plan file mechanism or explicitly authorized artifact; otherwise present in chat. Do not write repo files just to persist a plan. Include overall completion condition, recommended approach, phases, dependencies, verification gates, acceptance criteria, unresolved risks and unproven assumptions. For multiple PRs include landing sequence and human review/merge gates.

Keep proportional; stop after delivery. Refine on request, never transition directly to implementation.
