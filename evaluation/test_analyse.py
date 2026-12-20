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


if __name__ == '__main__':
    unittest.main()
