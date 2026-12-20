# Using the harness evaluation and historical audit

Start with the history you already have. No Claude invocation, installation or API key is needed for the metrics collector. The A/B suite remains a separate, operator-run procedure.

## 1. Get the evaluation pack

In your local Harness-setup checkout, update to a reviewed revision containing this directory and run from the repository root. Python 3.8+ is required for the collector (standard library only).

```sh
python3 evaluation/analyse.py --help
(cd evaluation && python3 -m unittest -v test_analyse)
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

The collector reads parent JSONL transcripts directly in that directory and matching session subagent sidecars under <session>/subagents/agent-*.jsonl. It ignores other nested directories and symlinked transcript files/directories. Select a trusted directory, preferably a stable snapshot of completed sessions. It never executes logged commands, invokes Claude or makes network requests. It emits no transcript text, tool arguments, paths or session IDs. The supported record shape is tested on synthetic fixtures, not yet on your installed version; inspect missing-data counters before interpreting results.

### Read the output

- scan: number of files and lines scanned, duplicate or unidentified records, and parse/read failures. File and line counts include records outside a date filter; they are not session counts within the window.
- groups: observed assistant message usage grouped by model and parent/subagent/ambiguous role. Conflicting parent/subagent attribution is assigned to the ambiguous group once; include it in total usage but not in either role's overhead. Counts and token totals are derived from deduplicated transcript snapshots, not provider invoices. Missing fields remain null or are counted in missing_values; partial sums are not full totals.
- unique_tool_calls and delegation_tool_calls: observed unique tool-call IDs and Agent/Task calls, not the number of successfully completed operations or spawned agents. Later snapshots can fill missing tool names and Read arguments without adding another call; conflicting known fields keep the first observation.
- repeated_exact_read_calls: repeated Read arguments within a transcript. A lead for investigating redundant reads, not proof of waste.
- observed_compaction_boundaries: identifiable recorded boundaries, not a guarantee of total compactions.

Date filters select records, not complete sessions. Forked records and incomplete metadata still limit attribution; cross-role conflicts are explicitly separated. A report cannot establish task success, latency, price, exact harness revision or comparative improvement. Do not compare differently sized or differently scoped workloads as if they were equivalent. Keep aggregates private unless sharing is authorized.

## 3. Run the qualitative audit

Install/update the existing context-audit skill and its grimoire/session-history.md reference through your normal reviewed harness installation, preserving the directory layout. There is no new always-loaded skill or hook.

In your authorized Claude Code environment, explicitly request:

```text
/context-audit Audit the historical session metrics in my local
claude-harness-metrics.json. Review context/delegation inefficiencies,
verification gaps and recurring skill problems for this project.
Read-only. Use aggregates first. Do not read raw transcripts yet.
```

Supply the actual report path. Claude should identify gaps and propose the smallest changes, not modify the harness. If necessary, ask separately for a targeted qualitative sample, specifying the authorized project, dates, sample size and data handling restrictions. Use only approved, minimized/redacted excerpts. Unlike the Python collector, material supplied to Claude for reasoning may be processed by the configured model service. Do not give Claude raw company logs or sensitive material unless your organization's policy explicitly permits that processing. If it does not, keep the audit aggregate-only or review examples locally yourself.

For a specific run with suspicious verification claims, request an evidence audit within that same scope: compare claims and material decisions with recorded tool results and actual permitted artifacts; distinguish missing evidence from a proven failure. No mandatory extra logs or cross-vendor reviewers.

## 4. Run the controlled A/B evaluation

Use [README.md](README.md) for the pinned revisions, isolated setup, trial protocol and safety gates, [cases.md](cases.md) for prompts and modes, and [rubric.md](rubric.md) for operator scoring. The historical analyzer is not an automated A/B runner. Start with a smoke pair, prioritize cases informed by real usage, then repeat matched trials as specified. Keep the oracle and rubric outside the evaluated session and run candidate code only under the separately restricted execution environment described in README. No production access or unauthorized external writes.

## 5. Decide what to change

Use real usage to select the next optimization, verify that the supposed problem is not already covered by existing policy, and propose the smallest justified change. Keep historical observations separate from paired experimental evidence. Review and authorize changes separately. Re-run affected tests before claiming an improvement.
