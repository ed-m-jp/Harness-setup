# Skill catalogue

A human-readable reference to the 23 active Claude Code skills in this harness. See the [setup guide](../README.md) for installation and the [global policy](../CLAUDE.md) for authority and execution rules.

The links below open each skill's authoritative `SKILL.md`. Invocation guidance describes intended usage, not additional permissions or guaranteed automatic dispatch. Explicit-only skills have model invocation disabled; other skills may be selected when relevant, subject to their own rules and the caller's authority.

## Planning and execution

| Skill | Purpose | When to use |
| --- | --- | --- |
| [`interview-planner`](interview-planner/SKILL.md) | Clarify requirements and produce evidence-driven plans with checkable completion gates. | Request a plan or use for Deep work; no implementation. Deep plans require approval. |
| [`pimp-my-code`](pimp-my-code/SKILL.md) | Coordinate Light, Standard and Deep implementation, independent review, QA and authorized draft delivery. | Use for a task, approved plan or selected step. Delegation inherits scope; implementation-only work stops at verified changes. |
| [`workflow`](workflow/SKILL.md) | Execute scoped changes and approved plans with observable completion criteria. | Used during implementation; handles phases, regression checks and completion. |
| [`who-should-it-be`](who-should-it-be/SKILL.md) | Choose models and reasoning effort based on task complexity and delegation value. | Consult when selecting models or delegating; does not switch the running session automatically. |

## Engineering standards

| Skill | Purpose | When to use |
| --- | --- | --- |
| [`less-is-more`](less-is-more/SKILL.md) | Independently inspect self-documenting code and unjustified complexity. | Required for source changes before final delivery verification; standalone read-only inspection; caller owns authorized cleanup. |
| [`why`](why/SKILL.md) | Trace behaviour and recover historical rationale. | On demand, isolated foreground read-only investigation. |
| [`coding-conventions`](coding-conventions/SKILL.md) | Apply PHP and JavaScript/TypeScript coding conventions. | Consult when writing or reviewing relevant code. |
| [`development-principles`](development-principles/SKILL.md) | Guide architectural choices, boundaries and abstraction decisions. | Consult when making design or implementation trade-offs. |
| [`env-config`](env-config/SKILL.md) | Apply environment-variable and configuration-access rules. | Consult when adding or changing configuration. |

## Review and performance

| Skill | Purpose | When to use |
| --- | --- | --- |
| [`pull-request-review`](pull-request-review/SKILL.md) | Review local, staged-only or explicitly requested PR changes using adaptive independent review and risk-based specialists. | Invoke for a code review or an authorized review gate; read-only review, with separately approved comment publication. |
| [`generate-review-guidance`](generate-review-guidance/SKILL.md) | Generate or refresh evidence-backed project-specific review guidance in native project memory. | Manual only; authorized project-memory updates, no source edits. |
| [`big-o-audit`](big-o-audit/SKILL.md) | Identify asymptotic performance and memory problems, including existing bottlenecks. | Request a standalone complexity audit; read-only, independent challenge when justified. |

## Testing and QA

| Skill | Purpose | When to use |
| --- | --- | --- |
| [`qa-planner`](qa-planner/SKILL.md) | Plan and coordinate independent behaviour-driven browser and non-browser QA, collecting current evidence. | Standalone requests require plan approval; delegated QA inherits approved scope. Non-production only. |
| [`testing`](testing/SKILL.md) | Select and execute relevant tests, build checks and regression verification. | Used during implementation and corrections; record actual results and gaps. |
| [`playwright-cli`](playwright-cli/SKILL.md) | Operate named browser sessions and verify web behaviour using the installed Playwright CLI. | Use for browser automation or QA; QA must be headed and use approved targets. |
| [`ux-assessment`](ux-assessment/SKILL.md) | Evaluate usability, accessibility, clarity and user experience with evidence-backed recommendations. | Manual only; review a screen, flow, design, spec or implementation. |

## Delivery and operations

| Skill | Purpose | When to use |
| --- | --- | --- |
| [`create-pr`](create-pr/SKILL.md) | Create or update one authorized, scoped draft PR using deterministic identity preflight and QA evidence. | Request draft delivery or invoke from an authorized workflow; never marks ready or merges. |
| [`pr-watch-handler`](pr-watch-handler/SKILL.md) | Assess actionable PR feedback, CI failures and conflicts, correct valid issues and rearm monitoring. | Loaded on actionable watcher notifications or explicitly requested recovery; requires existing authority for mutations. |
| [`devsync`](devsync/SKILL.md) | Preview or synchronize the working tree to its configured dev box. | Request a preview or authorize a sync, including before QA; no unapproved extra remote actions. |

## Harness and professional improvement

| Skill | Purpose | When to use |
| --- | --- | --- |
| [`handoff`](handoff/SKILL.md) | Extract decisions, failed approaches, verified state and next actions into a paste-ready continuation prompt. | Manual only; read-only context rollover into a fresh agent/session, with optional focus. |
| [`context-audit`](context-audit/SKILL.md) | Inspect context consumption, loaded instructions, memory, settings and MCP overhead. | Request a read-only static or measured context audit. |
| [`harness-audit`](harness-audit/SKILL.md) | Learn from agent behaviour and assess harness effectiveness across revisions. | Manual only: reflect (current session), history (authorized past sessions), compare (revision and evaluation evidence). |
| [`ai-engineering-assessment`](ai-engineering-assessment/SKILL.md) | Assess AI-native engineering maturity from demonstrated practices, infrastructure and outcomes. | Manual only; use for capability or career reassessment. |

## Common commands

```text
/harness:interview-planner <task>
/harness:pimp-my-code <task>
/harness:less-is-more [scope or diff]
/harness:why <behaviour, symbol or decision>
/harness:pull-request-review local
/harness:pull-request-review local staged-only
/harness:pull-request-review <PR URL>
/harness:qa-planner <task or PR>
/harness:create-pr
/harness:harness-audit reflect
/harness:harness-audit history <authorized scope>
/harness:harness-audit compare <baseline and candidate>
/harness:context-audit
/harness:handoff [optional next-session focus]
```

Authorized delivery at any depth coordinates workflow, readability inspection, testing, local independent review, QA and create-pr; Deep requires an approved plan, and selected steps respect their scope. Multi-PR coordination and delegated runs use the on-demand coordination Grimoire; the watcher handles actionable feedback under standing permission. Human ready/merge authority remains unchanged. For historical metrics and controlled evaluation, see the [evaluation usage guide](../../evaluation/USAGE.md).

This catalogue is documentation only. Keep it in sync when skills are added, renamed or retired; do not import it into always-loaded agent instructions.
