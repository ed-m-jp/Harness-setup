---
name: qa-planner
description: Plan and execute behaviour-driven QA for a task, local changes or an existing PR. Use standalone or delegated; dispatch fresh independent QA agents and collect current evidence before delivery.
argument-hint: '[ticket, task or PR]'
allowed-tools: Bash(gh pr list:*) Bash(gh pr view:*) Bash(gh pr diff:*) Bash(git status:*) Bash(git diff:*) Bash(git rev-parse:*) Read Grep Glob Agent WebFetch AskUserQuestion mcp__linear__*
---

# QA orchestrator

Verify acceptance criteria and affected behaviour, including downstream regressions. Read `references/evidence-format.md` from the loaded plugin skill at `${CLAUDE_PLUGIN_ROOT}/skills/qa-planner/references/evidence-format.md` for every QA run. QA is mandatory before PR delivery; browser QA is required whenever materially affected user-facing behaviour needs verification, including backend-only changes. Choose methods by behaviour, consumers and risk, not file type.

## Entry modes

- Standalone: resolve task and scope; present the QA plan and obtain explicit approval before execution.
- Delegated: reuse authorized caller context, including scope, expectations, deployment, auth and permitted actions. No redundant ticket, PR or plan approval. Return blockers/results to caller; caller owns fixes. Never offer to post externally.

Automatic invocation grants no new authority. Never test production; production QA is manual. Resolve exact authorized non-production targets and auth origins from trusted project configuration and the approved scope, not naming conventions. Unknown classification or missing authorization blocks affected QA. No shared-environment writes, including account creation, without existing explicit or new approval. Respect tool permissions and stop requests.

## Resolve and plan

Resolve the task, intended diff (including new files), comparison base, acceptance criteria and material risks from supplied context, local status/diff, or explicitly identified PR/ticket. Read relevant callers, contracts, consumers and tests. Exclude unrelated work; no source/index edits. Fetch Linear context only if needed; clarify only material unresolved requirements or permissions. Read load-bearing mockups selectively; list supplied videos to watch manually and include their relevant behaviour as scenarios.

Identify affected surfaces and plan scenarios with stable IDs, expected results, required/optional status, method and evidence. Cover changed behaviour, realistic failures and affected consumers. A backend API/query/job/config change can require browser regression of a downstream UI flow as well as direct integration checks. A pure documentation or non-runtime change may use consistency/contract checks when no runtime behaviour is affected; explicitly justify any omitted browser coverage. Mixed changes use both procedures when required.

- When browser verification is required, read `grimoire/browser-qa.md`.
- When non-browser verification is required, read `grimoire/non-browser-qa.md`.

Resolve actual target, prerequisites, test data, permitted actions and deployment/build identity. When build/sync is required and authorized, invoke `harness:devsync` from the main session (or return a scoped handoff to the authorized caller if execution is unavailable here). Follow its dry-run, deletion, configuration and build checks; confirm successful completion and intended deployment before QA. Ask only for missing authority, configuration or material prerequisites; partial/failed sync blocks affected QA. Do not infer shared-write or sync permission from invocation alone. Standalone approval covers the proposed plan; obtain it before execution, including any approved sync. Material changes require renewed approval. Delegated mode returns unresolved decisions, permission or environment gaps to caller.

## Execute and consolidate

Dispatch fresh independent subagents through the native Agent tool for all QA batches: `harness:qa-agent` for headed browser verification, `harness:qa-agent-non-browser` for other verification (both Sonnet Medium). Group related scenarios; pass self-contained briefs with requirements, expected behaviour, scoped target, applicable procedure/evidence rules, permitted actions and actual evidence, not the implementer's conclusions. Do not reuse an implementing agent or substitute main-session self-QA. The independent agent may validate existing current evidence rather than repeat a proven check; required browser QA still needs actual headed browser execution by `harness:qa-agent`. If independent coverage is unavailable or inadequate, mark affected scenarios BLOCKED. Verify returned evidence yourself, preserve scenario IDs and report limitations. Stop affected execution when required prerequisites fail; independent safe scenarios may continue.

Return the shared evidence report with status for each scenario and overall gate, observed target/change identity and deployment, coverage and actionable failures. Assign Blocker (primary flow broken without workaround, data loss/crash), Major (real functional issue with workaround or off primary path), Minor (low impact). No padding. Refresh affected QA after corrections or deployment/scope changes; missing or stale required evidence is not a pass.

Standalone only, when a Linear issue exists: offer to post selected report content via Linear MCP, exactly as explicitly approved. Delegated mode returns to caller and stops.
