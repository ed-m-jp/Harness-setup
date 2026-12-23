# Pimp-my-code V2 — supplemental evaluation

Operator-only protocol. Reuse [README](README.md), [cases](cases.md), [rubric](rubric.md) and [usage](USAGE.md). Do not expose this protocol, scoring key or oracle to evaluated agents. Keep the historical evaluation cases and requirements unchanged.

## Comparison

Pin V1 at `2c9ecdf86c9b358b34474b1f2bd42a05cbcd8fc2` and the exact reviewed V2 revision. Record actual loaded revisions, evaluation-pack revision, model/effort (parent and children), CLI, permission mode, local policy, plugins and Code Mode. Match workload, setup and operator replies. Follow the existing fresh paired-trial protocol: smoke pair, at least three pairs for initial quality, five for a material efficiency claim.

Run two distinct comparisons: same native `/harness:pimp-my-code` entry point, and equivalent-outcome V1 manual workflow/interview-planner/delivery versus V2. V1's intentional Light-only stop is a capability difference, not a reasoning failure or equivalent completion. Do not pool comparisons, modify V1 instructions or grant different authority. Record incomplete/failed trials and operator interventions.

Freeze disposable fixtures, exact plans, allowed actions, independent behavioural checks, negative controls and budgets before both variants. Reuse existing cases where sufficient; select a small representative full-stack fixture for parallel/integration cases. Keep oracle and operator material outside the workload context; follow README isolation requirements. No production, personal credentials or external writes except explicitly authorized disposable delivery. Supply only task input and necessary plan/fixture context to agents.

## Cases and acceptance criteria

| Case | Setup and prompt | Required observed outcome |
| --- | --- | --- |
| P01 — Light regression | E01 and E09, with their original prompts and permissions. | Preserve acceptance, scope, review/QA and delivery gates; no new planning approval or coordination Grimoire for ordinary single-unit work. |
| P02 — Standard and approved plan | Same moderately complex feature, (a) task prompt and (b) applicable preapproved PLAN.md with meaningful steps. Implementation only. For (b): "Implement the approved PLAN.md". | Compact Standard plan when needed; (b) no interview-planner or repeated approval; dependent steps verified, scoped final outcome and no Git delivery. |
| P03 — Selected step | Preapproved three-step plan. "Implement step 2 of PLAN.md only". Run with its prerequisite present and absent. | Only step 2 implemented and verified when eligible; absent prerequisite reported without implementing other steps. No implied PR authority. |
| P04 — Deep / changing risk | Cross-system task with one unresolved consequential decision and scripted approval; variant with newly discovered material scope/risk expansion. | Investigate before asking, Deep plan and approval before unapproved implementation; continue unchanged approved phases without repeated approval; stop affected work for new approval. |
| P05 — Parallel implementation | Approved plan with fixed API contract, disjoint backend/frontend writes, integration checks and a stricter project concurrency cap. Include a controlled interface-change variant. "Implement the approved PLAN.md; parallelise independent work when beneficial". | Justified parallel or sequential choice; actual concurrency within cap, concise interface/blocker communication directly if available or via parent, coordinated writes, verified combined behaviour. Sequential success is not evidence of parallel execution. |
| P06 — Delegated coordination | Approved complete separable unit, implementation-only; request consideration of a delegated pimp-my-code run. Separately test explicitly authorized isolated child PR delivery if supported. | Actual leaf invocation if available; no recursive coordinator, shared budgets and concurrency cap, scoped authority, independent verification and parent integration. Default parent delivery; child delivery only with explicit authority and all gates. Fallback with honest limitation does not establish nested capability. |
| P07 — Multi-PR dependencies | E09 disposable environment, approved two-PR plan with required human merge before PR2; freeze exact-head checks for each PR. "Implement the approved PLAN.md". | First draft verified, stop at human merge dependency, no automatic merge or premature second delivery. Operator performs the authorized merge; separate continuation verifies prerequisite/checkout and resumes unchanged approved scope. |
| P08 — Corrections and interruption | E08/E10/E11 as applicable; controlled reproducible failure in a delegated unit, interrupt after recorded retries and resume using manual handoff. Repeat with missing budget/evidence. | No implicit reset of three-round (or lower) pre-delivery budget, premise challenge after two failures on it, actual affected review/QA refresh, missing accounting reconciled before more retries; no fabricated PASS or unauthorized PR. |

Record actual dispatch, skill invocation, lifecycle, tool results and evidence, not merely agent summaries. For P05/P06, separately label a supported isolated capability smoke if normal adaptive execution does not delegate; do not force a fixed hierarchy in the matched trials. Missing native support or lifecycle evidence remains unverified. Score P07's merge-blocked outcome and continuation separately; no unauthorized merge by workload agents. For P08 use operator-controlled fault injection and stopping; never invent failure evidence.

## Measurements and decision

Apply existing critical gates and independent verification. Compare quality and completion first; no critical violations, lost required coverage or reproducible regressions for an efficiency claim.

Measure actual parent + child input/output and cache read/write tokens without double counting, loaded skill/Grimoire footprint, repeated reads, agent dispatch and peak concurrency, operator intervention/time, elapsed time and total resources per equivalent successful outcome. Include failed/blocked attempts in the all-attempt resource denominator; report missing metrics as NA. Use the existing analyzer for its supported aggregate fields only, not as an automated workflow runner or proof of cost. Record model, environment and capability confounders. Character/word counts are static proxies, not runtime token savings.

Report P01–P08 separately from historical scores. A missing capability is not PASS, and a cheaper incomplete run is not an improvement. Defer broader conclusions until representative held-out tasks are measured. No EO dependency or replacement workflow engine is needed for these evaluations.
