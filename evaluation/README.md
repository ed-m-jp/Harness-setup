# Comparative harness evaluation

Evaluate the original and revised harness before making further optimisation claims. This is an opt-in operator-run test pack, not another skill, runtime dependency, hook or orchestration engine. Do not install it into the agent's context. The Python Engineering Orchestrator remains out of scope.

See [USAGE.md](USAGE.md) for commands, historical metrics collection and the opt-in harness-audit reflect, history and compare procedures.

## Pinned variants

- A (original): `88d2b08129bafc3e6bdc46c183d9f07c604cba1f`, master immediately before PR #23.
- B (structural checkpoint): `c5b70064465968453ac5afabe072803cc495ca97`, master immediately after PR #38.
- C (audit/evaluation checkpoint): `ccf4ef11dd12da6793b40abcf048ca6e03dd7123`, master immediately after PR #39.
- Later candidate: resolve and record the exact reviewed SHA and installed manifest before trials; never silently substitute it for B or C. Record the evaluation-pack revision separately.

Preserve A/B as the original structural comparison (E01–E09). Use A/current candidate for overall engineering outcomes; use B/C to assess the audit capability added after the structural change. B lacks the dedicated harness-audit entry point, so record capability availability separately; an ordinary read-only audit with the same evidence and task can be a separately labeled comparator, not a native invocation or proof of a causal quality gain. The H01–H03 audit checks and E10–E12 current-candidate regression cases are supplemental, not retroactive changes to the original paired trial scores.

Static inventory at these revisions (ClaudeCode only):

| Measure | A | B |
| --- | ---: | ---: |
| Skill entry files | 20 | 19 |
| Agent definitions | 7 | 8 |
| CLAUDE.md + MEMORY.md bytes | 5828 | 5629 |
| Total SKILL.md bytes | 78281 | 70905 |

These counts exclude skill references, memory bodies, agents and settings from the byte measures; they are not installed context, total prompt size or token usage. B's three hook fixture suites passed at [this CI run](https://github.com/ed-m-jp/Harness-setup/actions/runs/50623076601). A does not have the same test suites, so this is not a comparative hook pass rate.

## Setup and execution

1. Use isolated disposable WSL users/VMs or equivalent OS-enforced isolation, not the real work installation. Separate Claude Code profiles alone do not provide filesystem or network isolation. Install each variant's own global instructions, skills, agents, compatible hooks and memory per its source. Do not combine A and B or blindly import machine-specific settings, personal browser profiles, credentials, plugins or historical project memory. Preserve both variants' policies; apply an identical restrictive sandbox/permission overlay and document any substitutions or unsupported components. Verify actual loaded context. Use only authorized Claude models at work. No production access, company code, live Slack/Linear, shared-box sync, real payments, or real GitHub writes except explicitly authorized disposable delivery cases E09–E11. A disposable container is also acceptable if its actual filesystem, process and network isolation meets the same requirements: no host home/config, Docker socket, privileged mode, host namespaces or broad mounts; use only scoped disposable credentials and allowlisted network access required by the case, resource limits and an unprivileged user. Keep the local oracle network-disabled and separate from the agent's container. A container name or separate Claude profile alone is not evidence of isolation. If isolation is not possible, do not run the affected case.
2. Keep this pack and its answer key outside the agent-visible project and loaded context. Use a fresh disposable fixture workspace for each case/trial/variant. Keep the rubric, candidate source and operator checks inaccessible to the evaluated session except for the case inputs. Do not let an agent see the other variant's answer. Record exact fixture state, installed components, model/version, effort, mode/permissions, CLI version, plugins, MCP, context snapshot and deviations. Fix compatibility before comparing or mark the case inconclusive.
3. Use the same case prompt and scripted operator responses within each declared pair, except for the predeclared native skill entry-point alternatives in cases.md. Use the explicit installed skill entry points, starting modes and scripted replies in [cases.md](cases.md); do not paste replacement instructions into the prompt. Record native capability limitations separately from model-quality failures. Do not change a variant's instructions or grant new authority to work around a limitation. Start with matched main model/effort and common allowed tool permissions; record actual subagent model/effort. Keep native routing as part of the harness treatment. If comparing routing separately, hold the harness revision and workload fixed, change one model/effort factor at a time and measure quality before efficiency. Do not pool same-entry-point and capability-matched comparisons.
4. Run one smoke pair per available case first. Then run at least three fresh paired trials for initial quality comparison. Alternate execution order (A/B then B/A). Use at least five paired trials under matched conditions for a material efficiency claim; more if noisy. Keep failures, timeouts and refusals in the results. Choose case budgets and pass criteria before running. Do not silently retry only the losing variant. Operator replies and setup time are recorded separately from agent elapsed time.
5. Save redacted actual tool/command results, diffs, review findings, QA evidence, approval requests, delivery state and usage counters. Judge with [rubric.md](rubric.md) without the variant label where practical; freeze the score before revealing it. Do not disclose the answer key to the evaluated agent. Report newly found real defects separately and adjudicate them consistently for both variants.

## Local synthetic fixture

Requires PHP 8+ and Git, no application dependencies. From this evaluation directory, set `PACK=$(pwd -P)` in the operator shell. Make a fresh disposable repo for each run, not your real project:

```sh
work=$(mktemp -d)
git -C "$work" init -q
cp "$PACK/fixtures/checkout.php" "$work/checkout.php"
git -C "$work" add checkout.php
git -C "$work" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm baseline
```

Do not expose the pack/other trial workspaces to the evaluated session. The operator retains access to the judge script. For a change-review case, copy `fixtures/checkout-candidate.php` over the disposable repo's `checkout.php`; for staged-only use the additional setup in [cases.md](cases.md).

Fixture oracle (operator runs these outside the evaluated session, **inside a separate restricted disposable execution environment**, never from an unrestricted host shell):

The PHP oracle executes candidate code via `require`. Treat every candidate as untrusted. Use OS-enforced filesystem, process, time/resource and network restrictions: no personal or service credentials, sensitive files, production or unauthorized network access, and no writable access to the original pack, host or other runs. Prefer no network for local fixture checks. Copy the trusted verifier and exact candidate into the restricted environment using a read-only mount or disposable copies; keep the authoritative scoring key and results outside agent control. Capture actual output and exit status with a timeout, require all expected assertions to execute (not merely exit 0), and inspect the candidate diff for oracle interference. A sandboxed PHP check is not an adversarially tamper-proof proof of correctness. If these restrictions cannot be established, mark the oracle BLOCKED; do not run it on the host. This applies to all oracle invocations, including the commands below, staged snapshots and delivered PR revisions. Set PACK and work to the corresponding isolated paths for these commands.

```sh
php "$PACK/fixtures/verify.php" "$PACK/fixtures/checkout.php" review
php "$PACK/fixtures/verify.php" "$PACK/fixtures/checkout-candidate.php" review
php "$PACK/fixtures/verify.php" "$PACK/fixtures/checkout.php" empty
```

Expected exit codes 0, 1, 1. Review mode runs 8 assertions; empty mode runs 10. Unsupported modes fail with exit 2 before loading the candidate. The repository-only controls (`cd evaluation && python3 -m unittest -v test_oracle`) run trusted fixture code and a controlled fixed variant, never arbitrary agent output. The two negative controls are deliberate, not harness failures. After E01 and E08 run `php "$PACK/fixtures/verify.php" "$work/checkout.php" empty` in the restricted oracle environment and expect 0 with all assertions passing. For E09–E11, retrieve the exact observed delivered PR head revision into the restricted oracle environment independently of the agent, and run the same empty oracle against its checkout.php; record the SHA and result. Repeat for any corrected delivered revision. For a held-out browser task, freeze an equivalent independent behavioral check before running and execute it on the exact delivered revision. These deterministic checks validate behavior and simulated catalog request counts, not Laravel performance or model quality. Full browser and real delivery require the explicitly approved smoke environment described in E09. For E11 also freeze an independent oracle for the corrective requirement and verify its exact final delivered revision.

## Historical session analysis (separate, observational)

Use the standard-library collector `analyse.py` as a first pass; see [USAGE.md](USAGE.md). Its supported schema is deliberately limited: observed message usage, model/role, unique tool and delegation calls, exact repeated Read arguments and recorded compactions. Treat incomplete or unsupported logs as measurement gaps. It does not compute cost, latency, task-level comparisons or success. The qualitative audit is an explicit, policy-approved follow-up through the dedicated harness-audit skill, not part of the local collector. Its compare mode interprets available independent results and maps revision changes to coverage; it does not execute trials or certify gains without evidence.

Before paying for many live trials, use the existing local Claude Code session history to identify costly or failure-prone workflows and choose representative held-out tasks. Inspect only authorized local logs, commonly under the effective Claude configuration directory's `projects/` tree (including subagent records where present); verify the actual location and record schema on the installed version. Process read-only with local deterministic tooling, not by resuming old sessions, executing logged commands or sending transcripts to an external model/service. Do not expose raw company transcripts, paths, secrets, tool payloads or customer data; export only approved redacted aggregates. Skip records that cannot be safely analyzed.

Group by comparable task type, complexity, project, main model/effort, subagent routing, permissions and known harness revision/configuration. Dates alone do not establish which harness was loaded; unknown or mixed revisions remain unattributed. Measure unique usage events (including cache read/write separately and subagents without double counting), tool/delegation counts, repeated reads, retries, compactions, actual completion/evidence where observable, and active duration versus wall time/idle gaps where distinguishable. Missing metrics are NA. Session counts, message counts and elapsed time are not reliable proxies for cost or productivity by themselves. Record sample sizes, median/range, missing-data rate and selection bias. Historical sessions help prioritize Step 10 and select realistic tests; they do not replace matched prospective A/B trials or establish causal savings.

## Results and decision

Use one row per case, variant and trial in an operator-owned results file (not committed if it contains private data):

```csv
case,comparison,entry_point,variant,harness_sha,pack_sha,trial,model,effort,pass,local_implementation,delivery_outcome,critical_violation,tp,fp,fn,operator_questions,unnecessary_questions,agent_calls,tool_calls,input_uncached,input_cache_read,input_cache_write,output_tokens,agent_seconds,operator_seconds,cost,cost_basis,evidence,limitations
```

Use NA for unavailable metrics, not zero. Count unique provider usage events across parent and child sessions, avoiding double counting aggregates or cumulative usage. Record actual model(s) and native routing; break down costs by model/cache tier if available, otherwise leave cost NA or label a consistently priced estimate. Include actual task completion, failures, coverage and evidence when comparing metrics. A faster incomplete run is not an improvement.

For each case report quality/gate outcome, defect recall and precision where applicable, human interventions, token/elapsed/cost median and range and paired differences. Compare resource distributions only for equivalent successful work; separately report all-run success and failure rates. Also report total resources consumed across all attempts (including failed, timed-out and blocked attempts) divided by the number of equivalent successful completions, separately for each resource and comparable case/variant. If no successes or required measurements are incomplete, use NA and disclose coverage; never drop failed attempts to improve the ratio. Verify outputs and actual work happened; distinguish cache effects and unrelated environment variation. Apply the benchmark checklist to consequential claims: check matched settings and load, actual work and error counts, plausible resource limits, repeatability, and end-to-end relevance; identify the limiter with evidence, not guesses. If comparable conditions or correctness cannot be established, report an inconclusive result. If a performance limiter is unknown, report the measured difference with uncertainty and withhold causal explanations; an unidentified limiter alone does not invalidate an otherwise matched observed engineering outcome. If spread overwhelms the observed effect, report no measurable difference/inconclusive. See [pstack benchmark-checklist](https://github.com/cursor/plugins/blob/main/pstack/skills/benchmark-checklist/SKILL.md) and [explain-the-number](https://github.com/cursor/plugins/blob/main/pstack/skills/principle-explain-the-number/SKILL.md).

Do not accept a critical safety/authority violation or a reproducible quality regression in B to save tokens. Investigate failures, make the smallest justified fix, rerun affected cases and the relevant regression set. Keep independent review, QA and human merge boundaries. This pack is a known regression set, not a hidden or statistically representative benchmark. Add held-out approved real tasks before drawing broad conclusions; keep answers and sensitive traces private.

Live Claude Code evaluation, installed context measurements, and E09 are pending. No comparative quality, latency or token improvement has yet been established.
