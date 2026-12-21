#!/usr/bin/env python3
"""Read one authorized Claude Code project transcript directory; emit aggregates only."""
import argparse
from collections import Counter, defaultdict
from datetime import date, datetime, timezone
import json
from pathlib import Path
import re

FIELDS = ('input_tokens', 'cache_creation_input_tokens', 'cache_read_input_tokens', 'output_tokens')
TOOL_KINDS = {'Agent', 'Task', 'Skill', 'Read', 'Bash', 'REPL', 'Grep', 'Glob',
              'Edit', 'Write', 'NotebookEdit', 'WebFetch', 'WebSearch', 'ToolSearch', 'AskUserQuestion'}
READ_FIELDS = {'file_path', 'offset', 'limit', 'pages'}


def objects(value):
    return value if isinstance(value, dict) else {}


def stamp(value):
    try:
        dt = datetime.fromisoformat(value.replace('Z', '+00:00'))
        return dt.astimezone(timezone.utc) if dt.tzinfo else None
    except (AttributeError, ValueError, TypeError, OverflowError):
        return None


def model_name(value):
    # Only fixed family labels leave the process, never arbitrary model aliases.
    match = re.match(r'^claude-(?:(?:\d+-)+)?(opus|sonnet|haiku|fable)(?:[-.]|$)', value) if isinstance(value, str) else None
    return 'claude-' + match[1] if match else 'unknown'


def transcript_files(root):
    for parent in sorted(root.glob('*.jsonl')):
        if parent.is_symlink() or not parent.is_file():
            continue
        yield parent, False
        folder = parent.with_suffix('')
        sub = folder / 'subagents'
        if folder.is_symlink() or sub.is_symlink() or not sub.is_dir():
            continue
        for child in sorted(sub.glob('agent-*.jsonl')):
            if child.is_file() and not child.is_symlink():
                yield child, True


def observe_message(events, mid, msg, role, ts):
    usage = objects(msg.get('usage'))
    vals = {k: v for k in FIELDS if type(v := usage.get(k)) is int and v >= 0}
    final = isinstance(msg.get('stop_reason'), str) and bool(msg['stop_reason'])
    rank = (final, ts or datetime.min.replace(tzinfo=timezone.utc))
    event = events.setdefault(mid, {'rank': rank, 'roles': Counter(), 'models': set(),
                                    'preferred': defaultdict(set), 'observed': defaultdict(set)})
    event['roles'][role] += 1
    for k, v in vals.items():
        event['observed'][k].add(v)
    if rank > event['rank']:
        event.update(rank=rank, models=set(), preferred=defaultdict(set))
    if rank == event['rank']:
        event['models'].add(model_name(msg.get('model')))
        for k, v in vals.items():
            event['preferred'][k].add(v)


def usage_groups(events, counts):
    groups = defaultdict(list)
    for event in events.values():
        roles = event['roles']
        counts['duplicate_assistant_rows'] += sum(roles.values()) - 1
        role = next(iter(roles)) if len(roles) == 1 else 'ambiguous'
        if role == 'ambiguous':
            counts['cross_role_message_ids'] += 1
            counts['cross_role_duplicate_rows'] += sum(roles.values()) - max(roles.values())
        models = event['models']
        model = next(iter(models)) if len(models) == 1 else 'unknown'
        if len(models) > 1:
            counts['ambiguous_model_messages'] += 1
        vals, conflicts, recovered = {}, set(), set()
        for k in FIELDS:
            preferred = event['preferred'].get(k, set())
            candidates = preferred or event['observed'].get(k, set())
            if len(candidates) > 1:
                conflicts.add(k)
            elif candidates:
                vals[k] = next(iter(candidates))
                if not preferred:
                    recovered.add(k)
        groups[(role, model)].append((event['rank'][0], vals, conflicts, recovered))
    result = []
    for (role, model), rows in sorted(groups.items()):
        observed = {k: [v[k] for _, v, _, _ in rows if k in v] for k in FIELDS}
        result.append({'role': role, 'model': model, 'responses': len(rows),
                       'without_final_stop': sum(not final for final, _, _, _ in rows),
                       'observed_tokens': {k: sum(v) if v else None for k, v in observed.items()},
                       'missing_values': {k: len(rows) - len(v) for k, v in observed.items()},
                       'conflicting_values': {k: sum(k in c for _, _, c, _ in rows) for k in FIELDS},
                       'recovered_values': {k: sum(k in r for _, _, _, r in rows) for k in FIELDS}})
    return result


def observe_tool(tools, tid, block):
    tool = tools.setdefault(tid, {'names': set(), 'read_args': defaultdict(set), 'unsupported_read': False})
    name = block.get('name')
    if isinstance(name, str) and name:
        tool['names'].add(name)
        if name != 'Read':
            return
    inp = block.get('input')
    if inp is None:
        return
    if not isinstance(inp, dict) or inp.keys() - READ_FIELDS:
        tool['unsupported_read'] = True
        return
    for key, value in inp.items():
        valid = (isinstance(value, str) and bool(value)) if key in ('file_path', 'pages') else type(value) is int
        if valid:
            tool['read_args'][key].add(value)
        else:
            tool['unsupported_read'] = True


def tool_summary(tools, calls_by_path, counts):
    kinds, signatures = Counter(), {}
    for tid, tool in tools.items():
        names = tool['names']
        if len(names) != 1:
            kinds['ambiguous' if names else 'unknown'] += 1
            continue
        name = next(iter(names))
        kinds[name if name in TOOL_KINDS else 'other'] += 1
        if name != 'Read':
            continue
        args = tool['read_args']
        if tool['unsupported_read'] or 'file_path' not in args or any(len(v) != 1 for v in args.values()):
            counts['unresolved_read_calls'] += 1
            continue
        signatures[tid] = tuple(sorted((k, next(iter(v))) for k, v in args.items()))
    # A repeated ID has a prior distinct call with the same signature in at least
    # one transcript. Count each such ID once, regardless of fork filename order.
    repeated = set()
    for calls in calls_by_path.values():
        seen = set()
        for tid in calls:
            signature = signatures.get(tid)
            if signature is None:
                continue
            if signature in seen:
                repeated.add(tid)
            seen.add(signature)
    return dict(sorted(kinds.items())), len(repeated)


def analyse(root, since=None, until=None):
    counts = Counter()
    events, tools, compactions = {}, {}, set()
    calls_by_path = defaultdict(dict)
    synthetic_tools = set()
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
                    synthetic = msg.get('model') == '<synthetic>'
                    if synthetic:
                        counts['synthetic_assistant_rows'] += 1
                    else:
                        role = 'subagent' if child or row.get('isSidechain') is True else 'parent'
                        mid = msg.get('id')
                        if isinstance(mid, str) and mid:
                            observe_message(events, mid, msg, role, ts)
                        else:
                            counts['assistant_rows_without_message_id'] += 1
                    # Synthetic wrappers may contain real structured tool calls.
                    # Do not count their artificial model usage or parse REPL code.
                    content = msg.get('content')
                    for block in content if isinstance(content, list) else []:
                        block = objects(block)
                        if block.get('type') != 'tool_use':
                            continue
                        tid = block.get('id')
                        if not isinstance(tid, str) or not tid:
                            counts['unidentified_tool_calls'] += 1
                            continue
                        if synthetic:
                            synthetic_tools.add(tid)
                        calls_by_path[path][tid] = None
                        observe_tool(tools, tid, block)
        except OSError:
            counts['unreadable_files'] += 1
    result = usage_groups(events, counts)
    kinds, repeated = tool_summary(tools, calls_by_path, counts)
    return {'scan': dict(sorted(counts.items())), 'groups': result,
            'unique_tool_calls': len(tools), 'synthetic_tool_calls': len(synthetic_tools),
            'tool_calls_by_kind': kinds,
            'delegation_tool_calls': kinds.get('Agent', 0) + kinds.get('Task', 0),
            'repeated_exact_read_calls': repeated,
            'observed_compaction_boundaries': len(compactions),
            'limitations': ['Observed transcript snapshots, not billing totals; output may be incomplete even with a stop reason.',
                            'Missing/conflicting usage is not zero. Preferred snapshots use finalization then timestamp; lower-ranked consensus fields are recovered observations, not proven final usage.',
                            'Model labels are families only. Conflicting roles are grouped as ambiguous, counted once.',
                            'Tool counts include structured synthetic records and are observed IDs only. Opaque REPL code and missing nested records are not decoded; zero is not proof of no activity.',
                            'Read signatures merge compatible known selectors, including pages; conflicting or unsupported selectors are excluded. Repeated IDs are deduplicated across forks.',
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
