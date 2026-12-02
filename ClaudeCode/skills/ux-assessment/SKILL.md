---
name: ux-assessment
description: Assess how a screen, flow, or feature feels to use from the end user's side — clarity, effort, responsiveness, error recovery, trust, accessibility, and craft — and return prioritized, evidence-backed findings with concrete fixes and a scorecard. Works from a live app (browser tools), source code, Figma or screenshots, or a written spec. Use whenever the user asks for a UX or UI review, usability or design critique, heuristic evaluation, accessibility pass, "how does this feel", "is this intuitive", "would users get this", "what's wrong with this flow", wants to compare design options or iterations, or is about to ship a user-facing change — even if they never say "UX".
disable-model-invocation: true
---

# UX assessment

Judge a design the way its users will live it: can this person, in their real context, get what they came for quickly, confidently, and without anxiety? Best-practice compliance is a means, not the goal.

## Principles

- **User's seat, not designer's.** Every judgment answers "what does the user experience here?"
- **Evidence or it isn't a finding.** Tie each finding to a specific element or step and a concrete consequence for a job. Taste that doesn't change success, effort, or confidence is not a finding.
- **Few and sharp.** Rank by user impact; a long flat list hides what matters. There is no minimum count — if it's good, say so briefly.
- **Honest limits.** An expert review predicts problems; it doesn't observe real users. State what the inputs can't show and mark confidence.
- **Smallest fix first.** Propose the least change that removes the problem. Call for a rethink only when the structure is the problem.

## 1. Pick depth and mode

**Depth**
- **Quick check** — a casual "how does this feel?" about one screen: one-line frame, verdict, top 3 findings, Keep. Skip scorecard and journey.
- **Full assessment** — a feature, a flow, a pre-ship review, or when asked: everything below.

**Mode** — use every input available; design + code or live + code is strongest. Read the notes file for each input you use.

| Input | Can judge | Can't judge | Notes |
|---|---|---|---|
| Live app via browser tools | flows, real states, timing, layout shift, a11y tree, responsiveness | real user behavior | `references/modes/live.md` |
| Source code | state coverage, feedback wiring, semantics, validation, focus | rendered hierarchy, true timing | `references/modes/code.md` |
| Figma / screenshots | hierarchy, copy, layout, affordance, contrast | timing, motion, states not drawn | `references/modes/design.md` |
| Spec / idea | flow logic, step count, decisions, risks | anything visual or temporal | `references/modes/spec.md` |

**Live safety:** never trigger real-world consequences — no real payments, orders, messages, or deletions in production. Stop at the commitment step or use a test environment, and ask before submitting anything irreversible.

**Comparing options or iterations:** use the same frame and jobs for every option or run so the comparison is fair; `references/report.md` covers how to report it.

## 2. Frame the user

Write the frame before judging anything. Sources, in order: what the user said, project docs (CLAUDE.md, README, PRDs, design docs), the product itself. Label assumptions; ask only when a wrong assumption would flip the verdict.

- **Who:** primary user (first-time or returning, expertise) plus one constrained variant.
- **Context:** device, place, posture (one hand, standing, glare), network, time pressure, what's at stake (money, data, missing the moment).
- **Jobs:** the 1–3 things this must let them do, each with a done-condition ("has valid tickets and knows it").
- **Peak moments:** where commitment or anxiety peaks — paying, waiting for confirmation, showing a ticket at the gate. People remember an experience by its peak and its end, so these moments weigh most.

## 3. Walk the jobs

This is the main method. Walk each job as the user from a realistic entry point (a shared link, a notification, a search — not a convenient pre-set state) to the done-condition. At every step ask:

1. Do they know what to do now?
2. Can they see how to do it?
3. Does the control read as the way to their goal, in their words?
4. After acting, do they know it worked and what comes next?
5. What did it cost — taps, typing, reading, decisions, waiting, remembering?
6. How do they feel — 🙂 confident, 😐 hesitant, 😟 anxious or stuck?

Then re-walk the critical path as the variants that break designs: first-timer vs returning user; small phone, one hand; slow network; keyboard and screen reader; interrupted (back, refresh, app switch, return tomorrow); unhappy paths (bad input, declined payment, sold out mid-flow, expired session).

## 4. Sweep with the lenses

Read `references/lenses.md` and sweep each lens to catch what the walk missed, especially state coverage, accessibility, and timing thresholds. Report only what applies.

## 5. Rate and prioritize

Severity is the consequence for the user:
- 🚨 **Blocker** — fails or abandons the job, does something costly they didn't intend (money, data, a missed event), or a group of users is locked out.
- ⚠️ **Friction** — succeeds, but hesitates, errs and recovers, does avoidable work, or finishes unsure.
- ⭐ **Polish** — succeeds smoothly; the change makes it faster, clearer, or more pleasant.

Call 🚨 only when you can describe the user failing. Merge symptoms that share a root cause into one finding.

Confidence: **High** — observed live, or unambiguous in the design or code. **Medium** — strongly predicted by established patterns. **Low** — plausible; needs a user test.

Order findings by severity → on a core job and how many users hit it → at a peak moment → cheaper fix first.

Derive scores from the findings so runs stay comparable:
5 nothing to fix · 4 only ⭐ · 3 ⚠️, but the core job still flows · 2 the core job is visibly strained (several ⚠️ on it), or 🚨 elsewhere · 1 🚨 on a core job · n/a not assessable from these inputs (say why).

Verdict:
- **Ready** — no 🚨, and no ⚠️ on a core job.
- **Ready after fixes** — the problems are local: copy, states, feedback, layout.
- **Rethink** — a core job's structure is wrong (order, model, missing step); local fixes won't get it to good.

## 6. Report

Read `references/report.md` and write the report from its template — for a quick check too, keeping only the parts step 1 lists.
