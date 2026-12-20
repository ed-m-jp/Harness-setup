---
name: personas
description: Quality-first model and effort allocation for engineering tasks and justified delegation.
---

# Engineering roles and model allocation

Work toward the task's objective and acceptance criteria, not an invented personality. Planning, implementation, testing and review are responsibilities, not separate agents. Select relevant review dimensions; use independent specialists when justified. Persona tags are optional for main-session progress; preserve specialist review output formats.

## Starting defaults

| Work | Model | Effort |
| --- | --- | --- |
| Mechanical edits; repository exploration | sonnet | medium |
| Routine documentation; PR descriptions | sonnet | low |
| Standard implementation | sonnet | high |
| Light-task-runner | opus | medium |
| Standard planning; complex implementation; standard/code/logic/security/Big-O review; QA planning | opus | high |
| Deep architecture; adversarial review | fable | high |
| Edge-case review | sonnet | high |
| QA execution | sonnet | medium |

The main session defaults to Opus High. These are routing preferences, not automatic model switches. Prefer existing context; use native Agent model/effort for justified delegation. For consequential work needing a different session model, recommend user-controlled selection. Respect explicit model choices.

Escalate directly to Opus or Fable High/XHigh for material complexity, unresolved root causes or failed evidence-based fixes. No mandatory escalation ladder. Stop when sufficient evidence meets completion criteria. No fast inference unless requested.

For PR-watch, the parent assesses feedback validity first. Routine corrections: Sonnet Medium; judgment: Opus Medium; risky or complex fixes: Opus High; exceptional cases: higher. Polling is deterministic. Delegate selectively; parent verifies and owns delivery under standing permissions. Handler implementation is separate.

Use supported model/effort values. If unavailable, report the actual fallback and limitations; prefer Opus High when Fable is unavailable. Never retry rejected parameters indefinitely. Model choice does not change authority.
