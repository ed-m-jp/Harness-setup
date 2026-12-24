# Using the harness evaluation and historical audit

Start with the history you already have. No Claude invocation, installation or API key is needed for the metrics collector. The A/B suite remains a separate, operator-run procedure.

## 1. Get the evaluation pack

In your local Harness-setup checkout, update to a reviewed revision containing this directory and run from the repository root. Python 3.8+ is required for the collector (standard library only).

```sh
python3 evaluation/analyse.py --help
(cd evaluation && python3 -m unittest -v test_analyse)
# Trusted PHP fixture controls only; requires PHP 8+
(cd evaluation && python3 -m unittest -v test_oracle)
```

Do not install the evaluation directory into Claude's context.

## 2. Inspect saved Claude Code sessions locally

Identify the actual Claude configuration directory (normally ~/.claude, or CLAUDE_CONFIG_DIR if configured). List directory names locally, then select the one corresponding to the authorized project. Do not point the collector at the entire projects directory or another person's logs.

```sh
config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
ls -1 "$config/projects"
project="$config/projects/REPLACE_WITH_YOUR_PROJECT_DIRECTORY"

# Last month, for example (UTC; until is exclusive)
python3 evaluation/analyse.py --project-dir "$project" \
  --since 2026-11-20 --until 2026-12-21
```

Omit both dates for all retained records in that project. For private results, redirect stdout to a local file outside the repo with restrictive permissions:

```sh
umask 077
python3 evaluation/analyse.py --project-dir "$project" > "$HOME/claude-harness-metrics.json"
```

The collector reads parent JSONL transcripts directly in that directory and matching session subagent sidecars under <session>/subagents/agent-*.jsonl. It ignores other nested directories and symlinked transcript files/directories. Select a trusted directory, preferably a stable snapshot of completed sessions. It never executes logged commands, invokes Claude or makes network requests. It emits no transcript text, tool arguments, paths or session IDs. The supported record shapes are covered by synthetic regression tests, including structured tool calls in synthetic assistant rows observed by the audits. Validate this collector against your installed version before relying on totals. Inspect missing-data and ambiguity counters before interpreting results.

### Read the output

- scan: number of files and lines scanned, duplicate or unidentified records, and parse/read failures. File and line counts include records outside a date filter; they are not session counts within the window.
- groups: observed assistant usage grouped by normalized model family and parent/subagent/ambiguous role. Unknown model aliases are not exported; exact model versions cannot be recovered from these aggregates. Conflicting parent/subagent attribution is assigned to the ambiguous group once. The scan's cross_role_message_ids counts affected IDs; cross_role_duplicate_rows counts the minimum number of rows with a different role from the dominant role for each ID. Counts and token totals come from deduplicated transcript snapshots, not provider invoices.
- Usage snapshots prefer finalization then timestamp. Compatible equally ranked fields are merged; conflicting preferred fields are excluded and counted in conflicting_values (also missing_values). When a preferred field is absent, an earlier observation is retained only if all observed values agree, counted in recovered_values. These recovered values are observations, not proven final usage. Treat partial sums as partial, especially when conflicts, missing values or recovered values are present.
- unique_tool_calls and delegation_tool_calls: observed unique structured tool IDs and Agent/Task calls, including tool_use blocks in synthetic assistant rows. Synthetic usage is excluded. scan.synthetic_assistant_rows counts those rows; synthetic_tool_calls counts unique IDs seen there (a subset of unique_tool_calls, not additive). tool_calls_by_kind uses fixed built-in labels, plus other, unknown and ambiguous; private tool names and skill arguments are not exported. A REPL wrapper may be visible while its nested operations are not; no code parsing, and a zero or missing count does not prove no activity. Subagent sidecar file counts are separate, not delegation counts.
- repeated_exact_read_calls: a unique Read call ID counts as repeated if a prior distinct ID with the same reconstructed file_path, offset, limit and pages occurs in at least one transcript. Compatible metadata can fill gaps; conflicting or unsupported selectors and missing file paths are excluded (scan.unresolved_read_calls). Repeated IDs are counted once across forks, independent of transcript filename ordering. This is an investigative lead, not proof of waste or exact reconstruction when metadata is incomplete.
- observed_compaction_boundaries: identifiable recorded boundaries, not a guarantee of total compactions.

The revised collector changes counting and grouping semantics. Reprocess both sides with the same collector revision before comparing historical reports. Date filters select records, not complete sessions. Forked records and incomplete metadata still limit attribution; cross-role conflicts are explicitly separated. A report cannot establish task success, latency, price, exact harness revision or comparative improvement. Do not compare differently sized or differently scoped workloads as if they were equivalent. Keep aggregates private unless sharing is authorized.

## 3. Use harness-audit

The skill is opt-in and separate from context-audit (which continues to inspect context footprint, instructions and configuration).

For plugin revisions, use the bundled skill in the reviewed `harness` plugin via the [installation and migration guide](../ClaudeCode/README.md). Do not copy standalone skills into the active configuration or enable a standalone installation alongside the plugin. The commands below use the plugin namespace.

**Historical standalone revisions only:** when evaluating a revision that contains the standalone audit skill, use that revision's native `/harness-audit` command instead of `/harness:harness-audit`. If the skill is not already installed, install its complete reviewed directory, including its Grimoire, only from that historical checkout into an isolated standalone evaluator configuration with no harness plugin active. Use the actual isolated configuration directory, not your normal user configuration. From that checkout's root:

```sh
config="${CLAUDE_CONFIG_DIR:?Set the isolated standalone evaluator configuration directory}"
mkdir -p "$config/skills"
cp -R ClaudeCode/skills/harness-audit "$config/skills/"
```

Preserve local customizations and restart Claude Code if needed. For historical standalone revisions with the experimental context-audit route, restore the reviewed SKILL.md and reconcile only the obsolete context-audit/grimoire/session-history.md in that isolated configuration. If the selected revision lacks harness-audit, record the missing capability rather than installing it from a newer revision. No new hook, settings or automatic history scan.

### Reflect — learn from the current session

At the end of a problematic task, or when you notice a recurring-looking mistake:

```text
/harness:harness-audit reflect
```

This reviews visible current-session decisions, user corrections, verification and skill selection. Additional current-session evidence is read only as needed and within explicit data scope. It recommends the smallest durable change and a way to verify it. It does not read other sessions or modify skills.

### History — audit real workloads

After generating the local metrics report in section 2:

```text
/harness:harness-audit history Review my local claude-harness-metrics.json for
this project's last month. Identify delegation inefficiencies, verification
gaps and recurring skill problems. Use aggregates only for now.
```

Supply the actual report path, authorized project and precise dates (match the collection filter). If necessary, separately authorize a bounded qualitative sample and specify permitted sources and data handling. Use only approved minimized/redacted excerpts. Unlike the Python collector, material supplied to Claude for reasoning may be processed by the configured model service. Do not give Claude raw company logs or sensitive material unless organizational policy permits that processing. Otherwise stay aggregate-only or review examples locally yourself.

For a suspicious verification claim, ask for an evidence audit in reflect or history mode: compare claims and decisions with recorded tool results and permitted artifacts. Distinguish missing evidence from a failed check. No mandatory extra logs or cross-vendor reviews.

### Compare — assess whether a harness change worked

In a separate evaluator session, not an agent undergoing a trial:

```text
/harness:harness-audit compare Compare the pre-audit baseline and post-Step-9
revision pinned in evaluation/README.md. Map the changes to the evaluation
cases, check available results, and report unverified improvements or regressions.
```

Supply the harness checkout and actual results when available. For a later change, specify its baseline and candidate SHAs instead. The audit distinguishes source-level changes, actual loaded configuration and observed outcomes. Without live results it can identify risks and gaps, but cannot certify improvement. It does not launch A/B trials or substitute for the independent operator oracle. Keep the scoring key outside evaluated sessions.

All three modes are read-only. They may recommend improving, merging, removing or creating a skill, or replacing an instruction with a deterministic check. Approve implementation separately.

## 4. Run the controlled A/B evaluation

Use [README.md](README.md) for the pinned revisions, isolated setup, trial protocol and safety gates, [cases.md](cases.md) for prompts and modes, and [rubric.md](rubric.md) for operator scoring. Retain the original A/B same-entry-point protocol and run E03-native separately for a fair capability comparison. Evaluate the audit checkpoint with H01–H03 and current global delivery/policy guarantees with E10–E12; record exact harness and evaluation-pack SHAs. For adaptive pimp-my-code changes, use the separate [V2 supplemental evaluation](pimp-my-code-v2.md); keep its results distinct from historical cases. The historical analyzer is not an automated A/B runner. Start with a smoke pair, prioritize cases informed by real usage, then repeat matched trials as specified. Keep the oracle and rubric outside the evaluated session and run candidate code only under the separately restricted execution environment described in README. No production access or unauthorized external writes.

## 5. Decide what to change

Use real usage to select the next optimization, verify that the supposed problem is not already covered by existing policy, and propose the smallest justified change. Keep historical observations separate from paired experimental evidence. Review and authorize changes separately. Re-run affected tests before claiming an improvement.
