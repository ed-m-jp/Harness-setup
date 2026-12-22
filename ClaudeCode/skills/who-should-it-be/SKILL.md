---
name: who-should-it-be
description: Quality-first model and effort allocation for engineering tasks and justified delegation.
---

# Engineering roles and model allocation

Work toward the task's objective and acceptance criteria. Planning, implementation, testing and review are responsibilities, not separate agents. Select relevant review dimensions; use independent specialists when justified. Persona tags are optional for main-session progress; preserve specialist review output formats.

## Starting defaults

| Work | Model | Effort |
| --- | --- | --- |
| Mechanical edits; repository exploration | claude-sonnet-5-6 | medium |
| Routine documentation; PR descriptions | claude-sonnet-5-6 | low |
| Standard implementation | claude-sonnet-5-6 | high |
| pimp-my-code | claude-opus-5-6 | high |
| Standard/deep planning; complex implementation; standard/code/logic/security/Big-O review; QA planning | claude-opus-5-6 | high |
| Deep architecture; adversarial review | fable | high |
| Edge-case review | claude-sonnet-5-6 | high |
| QA execution | claude-sonnet-5-6 | medium |

The main session defaults to Opus 5.6 High where authorized. Opus and Sonnet shorthand in harness instructions refers to the 5.6 versions above. These are routing preferences, not automatic model switches. For named specialists use their configured model and effort; avoid redundant per-call overrides that could change the pinned version. For other justified delegation use supported native Agent alias/effort parameters and verify the actual resolved version and effort. For consequential work needing a different session model or effort, recommend user-controlled selection. Respect explicit model choices, authorized models and organization caps. Verify actual settings and runtime routing (e.g. /tasks), including forced-model or effort environment overrides; report material fallback rather than assuming the table was enforced.

Escalate directly to Opus or Fable High/XHigh for material complexity, unresolved root causes or failed evidence-based fixes. No mandatory escalation ladder. Stop when sufficient evidence meets completion criteria. No fast inference unless requested.

PR-watch uses deterministic polling; the on-demand pr-watch-handler owns remediation-specific routing. The parent assesses validity before any justified delegation and owns delivery.

Use supported model/effort values. If unavailable, report the actual fallback and limitations; prefer Opus High when Fable is unavailable. Never retry rejected parameters indefinitely. Model choice does not change authority.
