import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from datetime import date

from analyse import analyse


def assistant(mid, usage, *, final=True, content=None, model='claude-test', timestamp='2026-12-01T00:00:00Z'):
    return {'type': 'assistant', 'timestamp': timestamp,
            'message': {'id': mid, 'model': model, 'usage': usage,
                        'stop_reason': 'end_turn' if final else None, 'content': content or []}}


def write(path, *rows):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text('\n'.join(json.dumps(r) for r in rows) + '\n', encoding='utf-8')


class AuditTest(unittest.TestCase):
    def test_stream_fork_child_and_redaction(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            read = {'type': 'tool_use', 'id': 't1', 'name': 'Read', 'input': {'file_path': '/secret/private'}}
            final = assistant('m1', {'input_tokens': 10, 'output_tokens': 9}, content=[read])
            write(root / 'a.jsonl', assistant('m1', {'input_tokens': 99, 'output_tokens': 1}, final=False), final,
                  assistant('m2', {'input_tokens': 4}, content=[dict(read, id='t2'), {'type': 'tool_use', 'id': 't3', 'name': 'Agent'}]))
            write(root / 'fork.jsonl', final)
            write(root / 'a/subagents/agent-x.jsonl', assistant('m3', {'cache_read_input_tokens': 50}, final=False))
            write(root / 'unrelated/other.jsonl', assistant('outside', {'input_tokens': 999}))
            report = analyse(root)
            parent, child = report['groups']
            self.assertEqual(parent['observed_tokens']['input_tokens'], 14)
            self.assertEqual(parent['observed_tokens']['output_tokens'], 9)
            self.assertEqual(parent['missing_values']['output_tokens'], 1)
            self.assertIsNone(parent['observed_tokens']['cache_read_input_tokens'])
            self.assertEqual(child['observed_tokens']['cache_read_input_tokens'], 50)
            self.assertEqual(child['without_final_stop'], 1)
            self.assertEqual(report['unique_tool_calls'], 3)
            self.assertEqual(report['delegation_tool_calls'], 1)
            self.assertEqual(report['repeated_exact_read_calls'], 1)
            self.assertEqual(report['scan']['duplicate_assistant_rows'], 2)
            self.assertNotIn('secret', json.dumps(report))

    def test_cross_role_usage_is_ambiguous_regardless_of_winning_snapshot(self):
        for parent_final in (True, False):
            with self.subTest(parent_final=parent_final), TemporaryDirectory() as tmp:
                root = Path(tmp)
                parent = assistant('shared', {'input_tokens': 10, 'output_tokens': 3}, final=parent_final)
                child = assistant('shared', {'input_tokens': 20, 'output_tokens': 5}, final=not parent_final)
                write(root / 'a.jsonl', parent, assistant('p', {'input_tokens': 2}))
                write(root / 'a/subagents/agent-x.jsonl', child, assistant('c', {'input_tokens': 4}))
                write(root / 'z-fork.jsonl', parent)
                report = analyse(root)
                groups = {g['role']: g for g in report['groups']}
                self.assertEqual(groups['ambiguous']['responses'], 1)
                self.assertEqual(groups['ambiguous']['observed_tokens']['input_tokens'], 10 if parent_final else 20)
                self.assertEqual(groups['ambiguous']['observed_tokens']['output_tokens'], 3 if parent_final else 5)
                self.assertEqual(groups['parent']['observed_tokens']['input_tokens'], 2)
                self.assertEqual(groups['subagent']['observed_tokens']['input_tokens'], 4)
                self.assertGreater(report['scan']['cross_role_duplicate_rows'], 0)

    def test_later_tool_snapshots_fill_missing_metadata(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            read_args = {'file_path': '/private/file', 'offset': 1, 'limit': 4}
            write(root / 'a.jsonl',
                  assistant('m1', {}, final=False, content=[
                      {'type': 'tool_use', 'id': 't1'},
                      {'type': 'tool_use', 'id': 't2', 'name': 'Read', 'input': {'file_path': read_args['file_path']}},
                      {'type': 'tool_use', 'id': 't3', 'name': 'Read'}]),
                  assistant('m1', {}, content=[
                      {'type': 'tool_use', 'id': 't1', 'name': 'Agent'},
                      {'type': 'tool_use', 'id': 't2', 'input': {'offset': 1, 'limit': 4}},
                      {'type': 'tool_use', 'id': 't3', 'input': read_args}]),
                  assistant('m2', {}, content=[
                      {'type': 'tool_use', 'id': 't1'},
                      {'type': 'tool_use', 'id': 't2'},
                      {'type': 'tool_use', 'id': 't3', 'name': 'Read', 'input': read_args}]))
            report = analyse(root)
            self.assertEqual(report['unique_tool_calls'], 3)
            self.assertEqual(report['delegation_tool_calls'], 1)
            self.assertEqual(report['repeated_exact_read_calls'], 1)
            self.assertNotIn('/private/file', json.dumps(report))

    def test_time_window_unknown_and_bad_rows(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            write(root / 's.jsonl', assistant('before', {'input_tokens': 9}, timestamp='2026-11-30T23:59:59Z'),
                  assistant('good', {'input_tokens': True, 'output_tokens': 0}, model='private text'),
                  assistant('after', {'input_tokens': 9}, timestamp='2026-12-02T00:00:00Z'),
                  assistant('missing', {}, timestamp=None),
                  {'type': 'system', 'subtype': 'compact_boundary', 'uuid': 'c', 'timestamp': '2026-12-01T00:00:00Z'})
            with (root / 's.jsonl').open('a') as stream:
                stream.write('bad\n')
            report = analyse(root, date(2026, 12, 1), date(2026, 12, 2))
            self.assertEqual(report['groups'][0]['model'], 'unknown')
            self.assertIsNone(report['groups'][0]['observed_tokens']['input_tokens'])
            self.assertEqual(report['groups'][0]['observed_tokens']['output_tokens'], 0)
            self.assertEqual(report['scan']['missing_timestamp_skipped'], 1)
            self.assertEqual(report['scan']['malformed_lines'], 1)
            self.assertEqual(report['observed_compaction_boundaries'], 1)

    def test_symlink_is_not_read(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp) / 'project'
            root.mkdir()
            outside = root.parent / 'outside.jsonl'
            write(outside, assistant('private', {'input_tokens': 99}))
            (root / 'link.jsonl').symlink_to(outside)
            write(root / 'local.jsonl', assistant('local', {'input_tokens': 2}))
            self.assertEqual(analyse(root)['groups'][0]['observed_tokens']['input_tokens'], 2)

    def test_synthetic_tools_not_synthetic_usage(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            agent = {'type': 'tool_use', 'id': 'a1', 'name': 'Agent'}
            bash = {'type': 'tool_use', 'id': 'b1', 'name': 'Bash', 'input': {'command': 'private-command'}}
            repl = {'type': 'tool_use', 'id': 'r1', 'name': 'REPL', 'input': {'code': 'opaque Agent()'}}
            read = {'type': 'tool_use', 'id': 't1', 'name': 'Read', 'input': {'file_path': '/private/path'}}
            synth = assistant('synthetic-id', {'input_tokens': 999}, model='<synthetic>',
                              content=[agent, bash, read, {'type': 'tool_use', 'id': 's1', 'name': 'Skill'}])
            write(root / 'a.jsonl', assistant('m1', {'input_tokens': 7}, content=[agent, repl]), synth,
                  assistant('s2', {'output_tokens': 999}, model='<synthetic>', content=[dict(read, id='t2')]))
            write(root / 'fork.jsonl', synth)
            report = analyse(root)
            self.assertEqual(report['groups'][0]['responses'], 1)
            self.assertEqual(report['groups'][0]['observed_tokens']['input_tokens'], 7)
            self.assertIsNone(report['groups'][0]['observed_tokens']['output_tokens'])
            self.assertEqual(report['scan']['synthetic_assistant_rows'], 3)
            self.assertEqual(report['synthetic_tool_calls'], 5)
            self.assertEqual(report['unique_tool_calls'], 6)
            self.assertEqual(report['tool_calls_by_kind'], {'Agent': 1, 'Bash': 1, 'REPL': 1, 'Read': 2, 'Skill': 1})
            self.assertEqual(report['delegation_tool_calls'], 1)
            self.assertEqual(report['repeated_exact_read_calls'], 1)
            self.assertNotIn('private-command', json.dumps(report))
            self.assertNotIn('opaque Agent()', json.dumps(report))

    def test_sparse_and_conflicting_snapshots_are_order_independent(self):
        rows = [assistant('shared', {'input_tokens': 10, 'cache_read_input_tokens': 30, 'output_tokens': 1}, final=False),
                assistant('shared', {'input_tokens': 20, 'output_tokens': 9}),
                assistant('shared', {'input_tokens': 25, 'output_tokens': 9}),
                assistant('shared', {'cache_creation_input_tokens': 4}),
                assistant('other', {'cache_read_input_tokens': 50, 'output_tokens': 1}, final=False),
                assistant('other', {'cache_read_input_tokens': 60, 'output_tokens': 2}, final=False),
                assistant('other', {'input_tokens': 2})]
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            write(root / 'a.jsonl', *rows)
            report = analyse(root)
            write(root / 'a.jsonl', *reversed(rows))
            self.assertEqual(analyse(root), report)
            group = report['groups'][0]
            self.assertEqual(group['observed_tokens'], {'input_tokens': 2, 'cache_creation_input_tokens': 4,
                                                       'cache_read_input_tokens': 30, 'output_tokens': 9})
            self.assertEqual(group['conflicting_values']['input_tokens'], 1)
            self.assertEqual(group['conflicting_values']['cache_read_input_tokens'], 1)
            self.assertEqual(group['conflicting_values']['output_tokens'], 1)
            self.assertEqual(group['recovered_values']['cache_read_input_tokens'], 1)
            self.assertEqual(group['missing_values']['input_tokens'], 1)
            self.assertEqual(group['missing_values']['output_tokens'], 1)

    def test_read_page_ranges_and_fork_order(self):
        def read(tid, pages):
            return {'type': 'tool_use', 'id': tid, 'name': 'Read',
                    'input': {'file_path': '/private/document.pdf', 'pages': pages}}
        first = assistant('m1', {}, content=[read('t1', '1-2')])
        full = assistant('m2', {}, content=[read('t2', '3-4'), read('t3', '1-2')])
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            write(root / 'a.jsonl', first)
            write(root / 'b.jsonl', first, full)
            write(root / 'c.jsonl', first, full)
            report = analyse(root)
            self.assertEqual(report['repeated_exact_read_calls'], 1)
            self.assertEqual(report['unique_tool_calls'], 3)
            (root / 'a.jsonl').rename(root / 'z.jsonl')
            self.assertEqual(analyse(root), report)

    def test_conflicting_or_unsupported_tool_metadata_is_not_exact(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            read = {'type': 'tool_use', 'id': 't1', 'name': 'Read', 'input': {'file_path': '/private/file', 'pages': '1'}}
            write(root / 'a.jsonl', assistant('m1', {}, content=[read, dict(read, id='t2'),
                  dict(read, id='t3', input={'file_path': '/private/file', 'pages': '1', 'unknown': True}),
                  {'type': 'tool_use', 'id': 'ambiguous', 'name': 'Agent'}]),
                  assistant('m2', {}, content=[dict(read, input={'pages': '2'}),
                  {'type': 'tool_use', 'id': 'ambiguous', 'name': 'Bash'}]))
            report = analyse(root)
            self.assertEqual(report['scan']['unresolved_read_calls'], 2)
            self.assertEqual(report['tool_calls_by_kind']['ambiguous'], 1)
            self.assertEqual(report['repeated_exact_read_calls'], 0)
            self.assertEqual(report['delegation_tool_calls'], 0)

    def test_model_and_tool_aliases_are_not_exported(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            write(root / 'a.jsonl', assistant('m1', {}, model='claude-private-internal-alias',
                  content=[{'type': 'tool_use', 'id': 't1', 'name': 'mcp__private__tool'}]),
                  assistant('m2', {}, model='claude-opus-private-alias'),
                  assistant('m3', {}, model='claude-3-5-sonnet-20241022'))
            report = analyse(root)
            self.assertEqual({g['model'] for g in report['groups']}, {'unknown', 'claude-opus', 'claude-sonnet'})
            self.assertEqual(report['tool_calls_by_kind'], {'other': 1})
            self.assertNotIn('private', json.dumps(report))
            self.assertNotIn('20241022', json.dumps(report))


if __name__ == '__main__':
    unittest.main()
