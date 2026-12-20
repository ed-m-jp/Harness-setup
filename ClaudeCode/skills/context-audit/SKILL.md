---
name: context-audit
description: Read-only audit of Claude Code context, instructions, memory, skills, settings and MCP overhead using repository inspection, measured /context data or explicitly scoped historical session analysis.
user-invocable: true
---

# Context audit

Quality first: reduce context that adds no useful constraint, knowledge or evidence. Do not weaken safeguards or preferences to lower token counts. Audit is read-only; changes require separate authorization.

## Establish scope and evidence

Audit only requested global/project scope. Inspect the supplied repository copy or effective installed files; distinguish them. If /context output is available, use it to identify measured overhead. If not, proceed with a static audit and label runtime usage unknown. Ask for /context only when needed to measure a material claim. Never claim to have run an unavailable slash command.

## Inspect relevant sources

- Instructions and memory: trace actual loaded files/imports and on-demand links; distinguish always-loaded text from references and project memory. Find duplication, contradictions, stale rules, unnecessary templates and task-specific material loaded globally. Preserve unique user preferences and permissions.
- Skills and agents: distinguish discovery metadata from invoked bodies. Check redundant rules, overlapping responsibilities and unnecessary context/delegation. Prefer existing skills and progressive loading; do not split solely by line count.
- Settings, plugins and MCP: inspect relevant configuration without printing secrets. Identify active tools and measured overhead where known; don't assume fixed tokens per server or zero-cost CLI replacements. Recommend changes only with evidence, compatibility and capability trade-offs. No speculative compaction, output-limit or deny-rule changes.
- Execution: if traces exist, separate startup, task input, cached/uncached tokens where available, output, elapsed time, repeated reads and subagent overhead. Do not infer token savings from line counts.

## Historical session audit (opt-in)

When explicitly requested, load [session-history](grimoire/session-history.md) for scoped historical metrics and qualitative audit. Use aggregates first, inspect only authorized evidence, and preserve all read-only and confidentiality constraints. Do not scan history during ordinary audits.

## Report and validate

Report scope, source paths, measured versus estimated evidence and limitations. Count actual file bytes/lines as static size indicators, not token measurements. Rank findings by impact, quality/safety risk and effort; give the smallest correction and what must stay. No arbitrary health score or mandatory output template.

For authorized improvements, compare before/after static size and verify references and policy coverage. Measure live usage with comparable model, project, plugins and session conditions; evaluate quality on representative tasks before claiming runtime savings. Report unavailable measurements. Never edit settings, permissions, memory or instructions merely because the audit ran.
