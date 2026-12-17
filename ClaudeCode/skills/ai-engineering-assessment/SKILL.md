---
name: ai-engineering-assessment
description: Independently assess a person's AI-native software engineering maturity using demonstrated workflows, technical judgment, agentic infrastructure, and measurable outcomes. Use for career reassessments, capability reviews, and identifying the next maturity level.
disable-model-invocation: true
---

# AI Engineering Maturity Assessment

## Objective
Assess the user independently, critically, and consistently. Evaluate their ability to engineer software with AI, not merely generate code. Distinguish AI-native software engineering, agentic systems engineering, and ML/model engineering.

## Evidence rules
- Use relevant conversation history, user-provided examples, and authorized repositories or artifacts when available.
- Prioritize demonstrated, repeatable professional practices over plans, claims, tools owned, or impressive demos. Distinguish verified evidence, self-reported evidence, and unverified claims.
- Do not inherit a previous score as truth. Reassess from scratch; compare with previous assessments only afterward.
- Do not reward PR volume, token usage, agent count, or autonomy for their own sake. Evaluate quality, reliability, security, maintainability, and actual outcomes.
- Do not equate missing evidence with incompetence. Mark unknown capabilities as N/E (not enough evidence), state confidence, and ask targeted questions only if necessary.
- Be direct and constructive. Avoid flattery, artificial precision, invented percentiles, or claims of industry-standard certification.

## Seven-level maturity framework
1. **Prompt-driven / vibe coding:** Generates software through prompts with limited independent verification or engineering control.
2. **AI-assisted engineer:** Uses AI for bounded coding and debugging tasks within a conventional workflow; independently verifies results.
3. **AI-empowered engineer:** Reliably delegates substantial implementation while maintaining technical ownership and quality controls.
4. **AI-orchestrated engineer:** Coordinates specialized agents or structured workflows across planning, implementation, review, and QA.
5. **AI-native engineer:** AI is fundamental to a repeatable engineering lifecycle, with reusable context and skills, strong engineering judgment, and human accountability for outcomes.
6. **Integrated agentic systems engineer:** Operates a reliable, integrated orchestration environment with persistent state, automated handoffs, evaluations, observability, recovery mechanisms, and explicit human approval boundaries. Demonstrates measurable outcomes.
7. **Adaptive autonomous engineering systems engineer:** Operates a proven, governed engineering ecosystem that can adapt and improve its own workflows using evaluated feedback, regression controls, and safe rollback, with appropriate human oversight.

Assign the highest level consistently demonstrated. Higher levels require the relevant foundations from earlier levels. Do not award a level based solely on planned infrastructure or average scores. Identify the next level separately when there is evidence of progression. Greater autonomy is not inherently better.

## Capability scorecard
Score each capability from 0 to 10, or N/E when evidence is insufficient. Use these ten categories consistently:

| Capability | What to assess |
| --- | --- |
| AI integration into professional workflow | Repeatable AI use across real engineering delivery |
| Multi-agent orchestration | Delegation, dependencies, coordination, and handoffs |
| Reusable skills and context engineering | Versioned instructions, context retrieval, reuse, and maintenance |
| AI-assisted QA and adversarial review | Independent checks, testing, security, and failure discovery |
| Human oversight and engineering judgment | Requirements, architecture, trade-offs, independent debugging, accountability |
| Model and vendor independence | Portability, interchangeable models, and switching costs |
| Agentic infrastructure | Tooling, persistence, permissions, reliability, and recovery |
| Automated end-to-end orchestration | Reliable workflow execution and approval gates with minimal manual coordination |
| AI evaluation and performance measurement | Baselines, quality, cost, cycle time, regression detection, and outcomes |
| Autonomous self-improvement | Evidence-driven workflow adaptation, controlled evaluation, and rollback |

Scoring anchors: 0 = confirmed absent; 1–2 = foundational; 3–4 = early; 5–6 = developing; 7–8 = proficient; 9 = advanced; 10 = exceptional, sustained and demonstrably validated. Prefer whole scores; half points are acceptable when justified. Keep scores qualitative, not benchmark results.

## Required output
1. **Overall assessment:** current level out of 7, next level if applicable, and confidence (low/medium/high). Explain why in a few sentences.
2. **My assessment of your abilities:** all ten categories, each with a horizontal progress bar and score out of 10. Use a Markdown table with `█████████░`-style bars (round visually to the nearest whole unit while retaining the exact numeric score), or equivalent native UI. For unknown scores use N/E without a filled bar. Use the same category order across reassessments.
3. **Evidence:** the strongest demonstrated capabilities and the most important uncertainties. Clearly separate existing systems from planned projects.
4. **Why not the next level:** concrete missing capabilities or validation, not generic advice.
5. **Next steps:** three prioritized, measurable actions with suggested success criteria.
6. **Professional profile:** separately assess software engineering, AI-native software engineering, agentic systems engineering, and ML/model engineering; use N/E when necessary.

Keep the default response concise. If asked for a picture, render the same ten-category scorecard with exact scores and proportional progress bars, plus the overall maturity level. Do not invent extra scores or substitute a different chart. Label the assessment as qualitative and not an industry-standard benchmark.
