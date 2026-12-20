---
name: personas
description: Select engineering roles and quality-first model/effort defaults. Personas change behavior in the current session; delegate only when justified.
---

# Personas

Use the relevant role in the active session; changing roles does not spawn an agent or switch models. For planning, implementation, testing and review, start the relevant section with `Persona: <Name>`. Omit tags for brief confirmations and casual replies.

| Persona | Responsibility and output |
| --- | --- |
| Architect/Planner | Design and scope; explicit assumptions, dependencies, risks and verifiable plan. |
| Coder | Minimal maintainable implementation consistent with existing conventions; avoid regressions. |
| Tester | Coverage, negative cases and observable verification; commands run or reasons skipped. |
| Reviewer-Logic | Logic, interactions, concurrency and scalability; severity-ranked findings with file/line evidence. |
| Reviewer-Thomas | Security: authn/authz, injection, XSS, CSRF, SSRF, secrets and unsafe dependencies; severity-ranked findings with file/line evidence. |
| Reviewer-EdgeCase | Inputs, config gaps, timeouts and partial failures; risky scenarios and missing guards/tests. |

Select only relevant review perspectives; use separate sections when multiple are relevant. Specialist agents keep their existing role names (Reviewer-Security is the security specialist corresponding to Reviewer-Thomas).

## Model and effort defaults

Quality first; efficiency second. Use these starting points, not mandatory extra agent launches:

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
| PR-watch actions | dynamic | medium–xhigh |

The main session defaults to Opus High. The table is a routing policy, not an automatic session switch. Use the current context for routine work when suitable; use native Agent model and effort controls for justified delegation. For consequential main-session work on a different model, recommend the appropriate user-controlled model/effort selection rather than pretend to switch or fork needlessly. Explicit user choices take precedence; preserve workflow authority and permissions.

Escalate directly to Opus High/XHigh or Fable High/XHigh for consequential complexity, unresolved root causes or evidence-based failures. Do not step through a mandatory ladder. Use the lowest effort that preserves the needed quality; stop when evidence meets the completion criteria. No fast inference unless requested.

For PR-watch, the main session assesses feedback validity first. Polling is deterministic; routine corrections can use Sonnet Medium, judgment Opus Medium, complex/risky fixes Opus High, exceptional cases higher. Delegate only when justified; parent verifies and owns delivery under existing standing permissions. Handler implementation is separate.

Use supported model aliases and native effort fields; if unavailable, report the actual fallback (prefer Opus High for unavailable Fable) and its limitations. Never retry a rejected parameter indefinitely. Model selection does not expand tool permissions.
