#!/usr/bin/env python3
"""Read-only preflight fixtures; no real GitHub requests."""
import contextlib
import importlib.util
import io
import json
from pathlib import Path
import subprocess
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('delivery', Path(__file__).with_name('pr-delivery-preflight.py'))
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
BASE = 'acme/widgets'
HEAD = 'acme/widgets'
REF = 'task-1'
SHA = 'a' * 40
ARGS = ['lookup', BASE, HEAD, REF, 'master']


def pr():
    return dict(number=7, state='open', draft=True,
                html_url='https://github.com/acme/widgets/pull/7',
                head=dict(repo=dict(full_name=HEAD), ref=REF, sha=SHA),
                base=dict(repo=dict(full_name=BASE), ref='master'))


class PreflightTest(unittest.TestCase):
    def invoke(self, payload, extra=(), error=None):
        stdout, stderr = io.StringIO(), io.StringIO()
        with patch.object(mod.subprocess, 'run', return_value=subprocess.CompletedProcess([], 0, json.dumps(payload), ''),
                          side_effect=error) as call, contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
            code = mod.main(ARGS + list(extra))
        return code, stdout.getvalue(), stderr.getvalue(), call

    def test_empty_success(self):
        code, out, _, call = self.invoke([[]])
        self.assertEqual(code, 0)
        self.assertIsNone(json.loads(out)['number'])
        cmd = call.call_args.args[0]
        self.assertEqual(cmd[0:5], ['gh', 'api', '--hostname', 'github.com', '--method'])
        self.assertIn('GET', cmd)
        self.assertIn('--paginate', cmd)
        self.assertIn('--slurp', cmd)
        self.assertIn('head=acme:task-1', cmd)

    def test_existing_draft_and_expected(self):
        code, out, _, _ = self.invoke([[pr()]], ['--expect-number', '7', '--expect-sha', SHA])
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)['head_sha'], SHA)

    def test_failed_lookup_is_not_empty(self):
        code, out, _, _ = self.invoke(None, error=subprocess.CalledProcessError(1, ['gh']))
        self.assertEqual(code, 2)
        self.assertEqual(out, '')

    def test_malformed_lookup(self):
        for payload in (None, {}, [], [None], [[{}]], [[None]]):
            with self.subTest(payload=payload):
                code, out, _, _ = self.invoke(payload)
                self.assertEqual(code, 2)
                self.assertEqual(out, '')

    def test_multiple_across_pages(self):
        self.assertEqual(self.invoke([[pr()], [pr()]])[0], 2)

    def test_non_draft_and_closed(self):
        for change in (dict(draft=False), dict(state='closed')):
            self.assertEqual(self.invoke([[dict(pr(), **change)]])[0], 2)

    def test_mismatched_head_repo_or_base(self):
        for side, key, value in [('head', 'repo', {'full_name': 'acme/other'}),
                                 ('head', 'ref', 'other'), ('base', 'ref', 'develop'),
                                 ('base', 'repo', {'full_name': 'other/widgets'})]:
            candidate = pr()
            candidate[side][key] = value
            self.assertEqual(self.invoke([[candidate]])[0], 2)

    def test_invalid_identity(self):
        for change in (dict(number=True), dict(html_url='https://example.com/pull/7')):
            self.assertEqual(self.invoke([[dict(pr(), **change)]])[0], 2)

    def test_changed_or_disappeared_pr(self):
        for payload, number, sha in [([[]], '7', SHA), ([[pr()]], '8', SHA),
                                    ([[pr()]], '7', 'b' * 40), ([[pr()]], 'none', 'none')]:
            self.assertEqual(self.invoke(payload, ['--expect-number', number, '--expect-sha', sha])[0], 2)

    def test_expected_none_and_invalid_expectations(self):
        self.assertEqual(self.invoke([[]], ['--expect-number', 'none', '--expect-sha', 'none'])[0], 0)
        self.assertEqual(self.invoke([[]], ['--expect-number', 'none'])[0], 2)

    def test_default_reviewers(self):
        env = dict(PR_DEFAULT_REVIEWERS_OWNER='Acme', PR_DEFAULT_REVIEWERS='alice,bob')
        self.assertEqual(mod.reviewers(BASE, env=env)['reviewers'], ['alice', 'bob'])
        self.assertEqual(mod.reviewers('other/widgets', env=env)['reviewers'], [])

    def test_explicit_overrides_defaults_including_none(self):
        env = dict(PR_DEFAULT_REVIEWERS_OWNER='acme', PR_DEFAULT_REVIEWERS='alice,bob')
        self.assertEqual(mod.reviewers(BASE, 'carol', env)['reviewers'], ['carol'])
        self.assertEqual(mod.reviewers(BASE, '', env)['reviewers'], [])

    def test_no_config_and_bad_config(self):
        self.assertEqual(mod.reviewers(BASE, env={})['reviewers'], [])
        with self.assertRaises(ValueError):
            mod.reviewers(BASE, env={'PR_DEFAULT_REVIEWERS_OWNER': 'acme'})
        for raw in ('alice,', 'alice,ALICE', '--bad', 'alice;echo'):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                mod.reviewers(BASE, raw, {})

    def test_bad_repository_ref_rejected_before_call(self):
        for args in [('https://github.com/acme/widgets', HEAD, REF, 'master'),
                     (BASE, HEAD, '-bad', 'master'), (BASE, HEAD, 'a:b', 'master')]:
            with patch.object(mod.subprocess, 'run') as call:
                with self.assertRaises(ValueError):
                    mod.lookup(*args)
                call.assert_not_called()

    def remote_lookup(self, payload, remote, expected=SHA, head_ref=REF, head_repo=HEAD, error=None):
        stdout, stderr = io.StringIO(), io.StringIO()
        replies = [subprocess.CompletedProcess([], 0, json.dumps(payload), ''),
                   error if error is not None else subprocess.CompletedProcess([], 0, json.dumps(remote), '')]
        with patch.object(mod.subprocess, 'run', side_effect=replies) as call, contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
            code = mod.main(['lookup', BASE, head_repo, head_ref, 'master',
                             '--expect-number', 'none', '--expect-sha', 'none',
                             '--expect-remote-sha', expected])
        return code, stdout.getvalue(), stderr.getvalue(), call

    def test_new_pr_remote_sha_matches_exact_head(self):
        ref = 'feature/task-1'
        repo = 'fork/widgets'
        remote = dict(ref='refs/heads/' + ref, object=dict(type='commit', sha=SHA))
        code, out, _, call = self.remote_lookup([[]], remote, head_ref=ref, head_repo=repo)
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)['remote_sha'], SHA)
        self.assertEqual(call.call_count, 2)
        self.assertIn('head=fork:feature/task-1', call.call_args_list[0].args[0])
        self.assertEqual(call.call_args_list[1].args[0],
                         ['gh', 'api', '--hostname', 'github.com', '--method', 'GET',
                          'repos/fork/widgets/git/ref/heads/feature%2Ftask-1'])

    def test_changed_remote_head_blocks(self):
        remote = dict(ref='refs/heads/' + REF, object=dict(type='commit', sha='b' * 40))
        code, out, err, _ = self.remote_lookup([[]], remote)
        self.assertEqual(code, 2)
        self.assertEqual(out, '')
        self.assertIn('remote branch SHA differs', err)

    def test_missing_or_failed_remote_lookup_blocks(self):
        for error in (subprocess.CalledProcessError(1, ['gh']),
                      subprocess.TimeoutExpired(['gh'], 60)):
            with self.subTest(error=error):
                code, out, _, _ = self.remote_lookup([[]], None, error=error)
                self.assertEqual(code, 2)
                self.assertEqual(out, '')

    def test_malformed_or_wrong_remote_ref_blocks(self):
        for remote in (None, [], {}, dict(ref='refs/heads/other', object=dict(type='commit', sha=SHA)),
                       dict(ref='refs/heads/' + REF, object=dict(type='tag', sha=SHA)),
                       dict(ref='refs/heads/' + REF, object=dict(type='commit', sha='bad'))):
            with self.subTest(remote=remote):
                code, out, _, _ = self.remote_lookup([[]], remote)
                self.assertEqual(code, 2)
                self.assertEqual(out, '')

    def test_new_pr_appearing_blocks_before_remote_check(self):
        code, out, _, call = self.remote_lookup([[pr()]], None)
        self.assertEqual(code, 2)
        self.assertEqual(out, '')
        self.assertEqual(call.call_count, 1)

    def test_invalid_expected_remote_sha_blocks(self):
        code, out, _, call = self.remote_lookup([[]], None, expected='bad')
        self.assertEqual(code, 2)
        self.assertEqual(out, '')
        self.assertEqual(call.call_count, 1)


if __name__ == '__main__':
    unittest.main(verbosity=2)
