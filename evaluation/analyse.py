#!/usr/bin/env python3
"""Read one authorized Claude Code project transcript directory; emit aggregates only."""
import argparse
from collections import Counter, defaultdict
from datetime import date, datetime, timezone
import json
from pathlib import Path
import re

FIELDS = ('input_tokens', 'cache_creation_input_tokens', 'cache_read_input_tokens', 'output_tokens')


def objects(value):
    return value if isinstance(value, dict) else {}


def stamp(value):
    try:
        dt = datetime.fromisoformat(value.replace('Z', '+00:00'))
        return dt.astimezone(timezone.utc) if dt.tzinfo else None
    except (AttributeError, ValueError, TypeError, OverflowError):
        return None


def model_name(value):
    return value if isinstance(value, str) and re.fullmatch(r'claude-[a-z0-9.-]{1,70}', value) else 'unknown'


def transcript_files(root):
    for parent in sorted(root.glob('*.jsonl')):
        if parent.is_symlink() or not parent.is_file():
            continue
        yield parent, False
        # Only the documented sidecar layout; never traverse other directories.
        folder = parent.with_suffix('')
        sub = folder / 'subagents'
        if folder.is_symlink() or sub.is_symlink() or not sub.is_dir():
            continue
        for child in sorted(sub.glob('agent-*.jsonl')):
            if child.is_file() and not child.is_symlink():
                yield child, True


def analyse(root, since=None, until=None):
    counts = Counter()
    events, tools, compactions = {}, {}, set()
    for path, child in transcript_files(root):
        counts['subagent_files' if child else 'parent_files'] += 1
        try:
            with path.open(encoding='utf-8', errors='replace') as stream:
                for line in stream:
                    counts['lines'] += 1
                    try:
                        row = objects(json.loads(line))
                    except (ValueError, RecursionError):
                        counts['malformed_lines'] += 1
                        continue
                    ts = stamp(row.get('timestamp'))
                    if (since or until) and ts is None:
                        counts['missing_timestamp_skipped'] += 1
                        continue
                    if ts and ((since and ts.date() < since) or (until and ts.date() >= until)):
                        continue
                    if row.get('type') == 'system' and row.get('subtype') == 'compact_boundary':
                        uid = row.get('uuid')
                        if isinstance(uid, str) and uid:
                            compactions.add(uid)
                        else:
                            counts['unidentified_compactions'] += 1
                    if row.get('type') != 'assistant':
                        continue
                    msg = objects(row.get('message'))
                    if msg.get('model') == '<synthetic>':
                        continue
                    role = 'subagent' if child or row.get('isSidechain') is True else 'parent'
                    mid = msg.get('id')
                    if isinstance(mid, str) and mid:
                        usage = objects(msg.get('usage'))
                        vals = {k: v for k in FIELDS if type(v := usage.get(k)) is int and v >= 0}
                        final = isinstance(msg.get('stop_reason'), str) and bool(msg['stop_reason'])
                        # Prefer finalized snapshots; for ties use timestamp then completeness/output.
                        # Never add streamed snapshots or cumulative result counters together.
                        rank = (final, ts or datetime.min.replace(tzinfo=timezone.utc), len(vals), vals.get('output_tokens', -1))
                        old = events.get(mid)
                        if old:
                            counts['duplicate_assistant_rows'] += 1
                            if old[1] != role:
                                counts['cross_role_duplicate_rows'] += 1
                        if old is None or rank >= old[0]:
                            events[mid] = (rank, role, model_name(msg.get('model')), vals)
                    else:
                        counts['assistant_rows_without_message_id'] += 1
                    content = msg.get('content')
                    for block in content if isinstance(content, list) else []:
                        block = objects(block)
                        if block.get('type') != 'tool_use':
                            continue
                        tid = block.get('id')
                        if not isinstance(tid, str) or not tid:
                            counts['unidentified_tool_calls'] += 1
                            continue
                        if tid in tools:
                            continue
                        name = block.get('name')
                        inp = objects(block.get('input'))
                        key = None
                        if name == 'Read' and isinstance(inp.get('file_path'), str):
                            # Exact same argument range within one transcript, not proof of waste.
                            key = (path, inp['file_path'], str(inp.get('offset')), str(inp.get('limit')))
                        tools[tid] = (name in ('Agent', 'Task'), key)
        except OSError:
            counts['unreadable_files'] += 1
    groups = defaultdict(list)
    for rank, role, model, vals in events.values():
        groups[(role, model)].append((rank[0], vals))
    result = []
    for (role, model), rows in sorted(groups.items()):
        observed = {k: [v[k] for _, v in rows if k in v] for k in FIELDS}
        result.append({'role': role, 'model': model, 'responses': len(rows),
                       'without_final_stop': sum(not final for final, _ in rows),
                       'observed_tokens': {k: sum(v) if v else None for k, v in observed.items()},
                       'missing_values': {k: len(rows) - len(v) for k, v in observed.items()}})
    reads = Counter(key for _, key in tools.values() if key is not None)
    return {'scan': dict(sorted(counts.items())), 'groups': result,
            'unique_tool_calls': len(tools), 'delegation_tool_calls': sum(a for a, _ in tools.values()),
            'repeated_exact_read_calls': sum(n - 1 for n in reads.values()),
            'observed_compaction_boundaries': len(compactions),
            'limitations': ['Observed transcript snapshots, not billing totals; output may be incomplete even with a stop reason.',
                            'Missing usage is not zero. Forks/streaming deduplicated by message and tool IDs across the selected scope.',
                            'Role attribution follows transcript location/sidechain flag; cross-role duplicates are reported.',
                            'No cost, active duration, correctness, harness revision, retries or causal savings inferred.']}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project-dir', required=True, type=Path, help='one authorized project directory, not the projects root')
    parser.add_argument('--since', type=date.fromisoformat, help='inclusive UTC date, YYYY-MM-DD')
    parser.add_argument('--until', type=date.fromisoformat, help='exclusive UTC date, YYYY-MM-DD')
    args = parser.parse_args()
    root = args.project_dir.expanduser()
    if root.is_symlink() or not root.is_dir() or root.name == 'projects':
        parser.error('select a single existing non-symlink project directory')
    if args.since and args.until and args.since >= args.until:
        parser.error('--since must precede --until')
    report = analyse(root, args.since, args.until)
    if not report['scan'].get('parent_files'):
        parser.exit(2, 'No supported parent transcripts found in the selected directory.\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
