---
name: light-task-runner
description: Autonomous delivery of clear, low-risk engineering tasks through implementation, tests, lightweight review, QA and a draft PR when authorized. Use for Light implementation tasks; explicit user invocation authorizes scoped draft PR delivery unless the user limits it.
argument-hint: '[ticket or task]'
---

# Light Task Runner

Own the scoped task from investigation to verified delivery. Follow global policy and reuse the workflow, testing, QA and create-pr capabilities rather than duplicating their procedures.

## 1. Establish scope and exit condition

- Read the supplied ticket or task and relevant code, contracts, constraints and existing tests. Resolve technical uncertainty before asking.
- Confirm the task qualifies as Light: clear requirements, localized impact, low risk and reversible changes. File count alone is not a threshold.
- Define observable acceptance criteria and required verification before editing.
- Determine delivery authority. An explicit user invocation for implementation authorizes one scoped draft PR through create-pr unless the user limits delivery. Automatic invocation does not grant implementation or PR permission. Explanation and planning remain read-only; ordinary implementation without delivery authority ends at the verified diff.
- Inspect working-tree and staged changes. Preserve unrelated work; stop if isolation or safe scoped delivery cannot be assured.

The default exit condition for an explicitly invoked implementation task is acceptance criteria supported by evidence, required QA passed, and a verified draft PR link. Do not weaken the exit condition to finish.

## 2. Implement and verify

Follow workflow for the execution method. Keep the change minimal; reproduce bugs and confirm the mechanism where feasible. Run relevant tests, lint or static checks, and inspect actual results.

Invoke pull-request-review in local-diff mode before PR creation, passing the task scope and comparison baseline. Review the complete intended change, including new files. The review is read-only; the Light coordinator owns any corrections outside the review skill. Delegate an independent reviewer only when it adds value. No existing PR is required. Re-review affected changes after corrections.

Correct confirmed task-related defects without asking for routine approval. Re-run affected checks. At most three correction rounds across testing, review and QA after the initial implementation, or a lower user-specified limit. Each round needs new evidence or a justified hypothesis. After two attempts fail on the same premise, challenge the premise before trying again. Stop early for a genuine blocker; never retry indefinitely or broaden scope to clear a check.

## 3. QA before delivery

Use the existing QA-before-PR policy and create-pr evidence requirements. Coordinate the smallest relevant QA brief: target, auth, scope, concrete scenarios and expected results. For pre-PR browser QA, orchestrate qa-agent briefs from this conversation as supported by create-pr; run batches sequentially under current QA safety rules. Use qa-planner when its user-approved interactive workflow is needed.

- Confirm the non-production target, deployed change, test account and permitted actions. Use known, authorized context rather than asking for it again.
- If sync/build is user-managed or needed, request it and wait for confirmation. Obtain the required approval before shared-environment writes; do not infer it from Light invocation.
- Inspect scenario outcomes and evidence files from this run. Missing, stale, inconclusive or blocked required evidence is not a pass.
- If a fix changes verified behavior, re-run the affected checks and QA against the updated change.

Do not skip required QA, fabricate screenshots, bypass environment restrictions or post to Linear/Slack without the applicable permission.

## 4. Deliver and stop

If draft PR delivery is authorized and all required gates pass:

- Pass the scoped file list, ticket reference, base branch and current QA evidence to the actual create-pr skill. Do not bypass its branch guard, mandatory inputs or QA gates.
- Before committing, stop if unrelated staged changes remain or any intended file contains unisolated unrelated edits. Never stash, reset or discard user work to make delivery possible.
- Let create-pr create or update the appropriate scoped draft PR, commit and push within the authorized workflow. Verify the returned PR link and draft state. Existing PR-watch hooks handle subsequent events under their own standing permission and stop conditions; report if monitoring cannot be confirmed.
- Return the PR link and any material limitation. Do not mark ready or merge.

Without delivery authorization, finish at the verified implementation and report the evidence.

## Stop conditions

Stop and report the actual state, evidence and next required action if requirements are materially unclear, the work is no longer Light, scope or risk expands, required authorization or infrastructure is missing, or the correction budget is exhausted. For non-Light work, recommend Standard workflow or Deep interview-planner without silently expanding the authorization.

Respect user stop requests immediately. Do not create a PR with unmet required gates. The user owns review and merge.
