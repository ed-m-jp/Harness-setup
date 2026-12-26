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
| Routine adversarial review | claude-opus-5-6 | high |
| Deep architecture; exceptionally complex adversarial review | fable | high |
| Edge-case and readability review; historical rationale (why) | claude-sonnet-5-6 | high |
| QA execution | claude-sonnet-5-6 | medium |

The main session defaults to Opus 5.6 High where authorized. Opus and Sonnet shorthand in harness instructions refers to the 5.6 versions above. These are routing preferences, not automatic model switches. For fixed QA agents use their configured model/effort unchanged. For harness:pr-reviewer and harness:pr-reviewer-adversary apply the review routing below before dispatch; for other justified delegation use supported native Agent alias/effort parameters and verify the resolved version and effort. For consequential work needing a different session model or effort, recommend user-controlled selection. Respect explicit model choices, authorized models and organization caps. Verify actual settings and runtime routing (e.g. /tasks), including forced-model or effort environment overrides; report material fallback rather than assuming the table was enforced.

## Review dispatch

- General/code, logic, security and Big-O: harness:pr-reviewer with pinned Opus 5.6 High defaults; omit redundant model override. Edge-case: same agent, native Agent model `sonnet`, effort `high`; verify actual Sonnet 5.6 High. Readability: invoke the native forked harness:less-is-more skill (Sonnet 5.6 High frontmatter); verify actual restricted independent dispatch and model/effort, never substitute self-review. Standalone Big-O uses the Big-O route too. Historical rationale: invoke native forked harness:why (Sonnet 5.6 High frontmatter); pass the explicit question, repository, revision, target and applicable authority/confidentiality constraints; verify actual routing.
- Adversary: harness:pr-reviewer-adversary defaults to pinned Opus 5.6 High. Only exceptionally complex claims (e.g. consequential cross-system/concurrency/security reasoning with competing plausible explanations requiring unusually deep analysis) justify native `fable`, effort `high`. Explain why in one sentence; severity threshold triggers challenge, not Fable automatically. Preserve the one-challenge rule. Fable unavailable: pinned Opus High, disclose fallback.
- Check supported parameters and effective alias mapping/allowlists before use; native model aliases can inherit the parent's version. Do not change global environment/settings or main-session model to force a route. Verify actual model/effort via /tasks or available runtime evidence; a requested alias or self-report is not proof. If exact desired routing is unavailable, prefer authorized pinned Opus High where suitable, disclose actual fallback or unverified routing, and mark coverage BLOCKED if required quality/independence cannot be met. No repeated rejected dispatches.

Escalate directly to Opus or Fable High/XHigh for material complexity, unresolved root causes or failed evidence-based fixes outside the review routing above. No mandatory escalation ladder. Stop when sufficient evidence meets completion criteria. No fast inference unless requested.

PR-watch uses deterministic polling; the on-demand pr-watch-handler owns remediation-specific routing. The parent assesses validity before any justified delegation and owns delivery.

Use supported model/effort values. If unavailable, report the actual fallback and limitations; prefer Opus High when Fable is unavailable. Never retry rejected parameters indefinitely. Model choice does not change authority.
