# Report

Template, finding-quality bar, and comparison rules. Drop empty sections; never pad.

## Template

```markdown
# UX assessment: <feature>

**Verdict: <Ready | Ready after fixes | Rethink>** — <one or two sentences on how it feels to use, and why>
**Frame:** <who, context, jobs>
**Based on:** <inputs and mode> · **Not assessable:** <what, and why>

| Clarity | Effort | Feedback & feel | Error tolerance | Trust | Accessibility | Craft |
|---|---|---|---|---|---|---|
| 4 | 3 | 2 | 3 | 4 | 2 | 4 |

## Journey: <job>
| # | User does | Cost | Feels | Findings |
|---|---|---|---|---|
| 1 | Opens event page from a shared link | 2.8 s blank screen | 😐 | 3 |

## Findings
### 🚨 1. <what the user experiences, in their terms>
**Where:** <screen › element, journey step, or file:line>
**What happens:** <the concrete experience>
**Why it matters:** <consequence for the job>
**Fix:** <smallest concrete change>
**Confidence:** <High | Medium | Low> — <evidence>

**Also noticed:** <⭐ one-liners beyond the top ~10>

## Elevate
<1–3 additions that would make a job feel effortless or delightful, each tied to a journey moment>

## Keep
<up to 3 things that work and must not regress>

## Verify with users
<questions only real users can settle, each with the cheapest test that would settle it>
```

## Finding quality

Not this:

> ⚠️ Visual hierarchy could be improved. Consider making the CTA more prominent.

This:

> ### ⚠️ 2. Buyers have to read both buttons to find the one that buys
> **Where:** Event page › below the hero image (390×844)
> **What happens:** "Buy tickets" and "Add to favorites" are identical outlined buttons side by side, and the share row above them is the most colorful thing on screen. A first-time buyer pauses to compare labels.
> **Why it matters:** This is the entry to the core job on the most-visited screen; every buyer pays the hesitation.
> **Fix:** Make "Buy tickets" the only filled button, full width and sticky at the bottom on mobile; turn favorites into an icon button.
> **Confidence:** High — observed live.

## Comparing options or iterations

- **Options:** pick a winner per job, state the trade-off, and name what to borrow from the others.
- **Iterations:** show score changes, mark each previous finding resolved, open, or regressed, and list new findings separately. When the user is iterating toward a target, save the report as markdown so the next run reuses its frame.
