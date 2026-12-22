#!/usr/bin/env python3
"""Deterministic hook tests; fake CLI, no real browser or shared environment."""
import contextlib
import importlib.util
import io
import json
import os
from pathlib import Path
import shlex
import tempfile
import unittest
from unittest.mock import patch

HOOK = Path(__file__).with_name('qa-browser-lifecycle.py')
SPEC = importlib.util.spec_from_file_location('qa_lifecycle', HOOK)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class LifecycleTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.base = Path(self.tmp.name)
        self.project = self.base / 'project'
        rules = self.project / '.claude/hook-rules'
        rules.mkdir(parents=True)
        (rules / 'qa-browser.md').write_text('project rules')
        self.policy_path = self.project / '.claude/qa-browser.local.json'
        self.policy = {'target_origins': ['https://qa.example.test', 'https://staging.example.test:8443',
                                          'http://localhost:3000', 'http://127.0.0.1:8000'],
                       'auth_origins': ['https://login.example.test'],
                       'production_hosts': ['prod.example.test']}
        self.policy_path.write_text(json.dumps(self.policy))
        self.shared = self.project / '.playwright-cli'
        self.shared.mkdir()
        (self.shared / 'manual.yaml').write_text('manual data')
        self.home = self.base / 'home'
        self.home.mkdir()
        self.bin = self.base / 'bin'
        self.bin.mkdir()
        self.list_file = self.base / 'list.json'
        self.list_file.write_text(json.dumps({'browsers': [{'name': 'manual', 'status': 'open'}]}))
        cli = self.bin / 'playwright-cli'
        cli.write_text('#!/bin/sh\n[ "$*" = "list --json" ] || exit 99\ncat "$QA_TEST_LIST"\n')
        cli.chmod(0o700)
        self.env = dict(os.environ, HOME=str(self.home), CLAUDE_PROJECT_DIR=str(self.project),
                        PATH=str(self.bin) + ':' + os.environ['PATH'], QA_TEST_LIST=str(self.list_file))
        self.agent_type = 'qa-agent'
        self.env.pop('CLAUDE_PLUGIN_ROOT', None)
        self.root = self.home / '.cache/harness-browser-qa'
        self.number = 0

    def call(self, event, agent='a', code=0, **extra):
        data = dict(hook_event_name=event, agent_type=self.agent_type, agent_id=agent,
                    session_id='session', cwd=str(self.project), **extra)
        return self.invoke(data, code)

    def invoke(self, data, code):
        stdout, stderr = io.StringIO(), io.StringIO()
        mask = os.umask(0o077)
        try:
            with patch.dict(os.environ, self.env, clear=True), patch('sys.stdin', io.StringIO(json.dumps(data))), contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
                actual = MODULE.run()
        finally:
            os.umask(mask)
        self.assertEqual(actual, code, stderr.getvalue())
        return json.loads(stdout.getvalue()) if stdout.getvalue().strip() else {}

    def start(self, agent='a'):
        before = set(self.root.glob('*/state.json'))
        response = self.call('SubagentStart', agent)
        state = (set(self.root.glob('*/state.json')) - before).pop()
        prefix = json.loads(state.read_text())['prefix']
        self.assertIn(prefix, response['hookSpecificOutput']['additionalContext'])
        return state.parent, prefix + '-chrome'

    def pre(self, command, agent='a', code=0, background=False):
        self.number += 1
        ident = 'tool-' + str(self.number)
        self.call('PreToolUse', agent, code, tool_name='Bash', tool_use_id=ident,
                  tool_input={'command': command, 'run_in_background': background})
        return ident

    def post(self, ident, agent='a', success=True, **result):
        self.call('PostToolUse' if success else 'PostToolUseFailure', agent,
                  tool_use_id=ident, tool_response=result)

    def open_command(self, run, name, url='https://qa.example.test'):
        return f'playwright-cli -s={name} open --headed --browser=chrome --config={shlex.quote(str(run / "config.json"))} {shlex.quote(url)}'

    def test_normal_cleanup_preserves_evidence_and_manual(self):
        run, name = self.start()
        self.post(self.pre(self.open_command(run, name)))
        evidence = self.project / '.qa-evidence' / (name + '-s01.png')
        self.post(self.pre(f'playwright-cli -s={name} screenshot --filename=.qa-evidence/{evidence.name}'))
        evidence.write_bytes(b'image')
        (run / 'output/temp.yaml').write_text('temporary')
        self.post(self.pre(f'playwright-cli -s={name} close'))
        self.call('SubagentStop')
        self.assertFalse(run.exists())
        self.call('SubagentStop')
        self.assertEqual(evidence.read_bytes(), b'image')
        self.assertEqual((self.shared / 'manual.yaml').read_text(), 'manual data')

    def test_separate_agents_and_foreign_session(self):
        a, name = self.start()
        b, other = self.start('b')
        self.assertNotEqual(name, other)
        self.pre(f'playwright-cli -s={other} close', code=2)
        self.call('SubagentStop')
        self.assertFalse(a.exists())
        self.assertTrue(b.exists())

    def test_existing_name_blocks_open(self):
        run, name = self.start()
        self.list_file.write_text(json.dumps({'browsers': [{'name': name, 'status': 'open'}]}))
        self.pre(self.open_command(run, name), code=2)

    def test_invalid_open_and_shell(self):
        run, name = self.start()
        for cmd in [self.open_command(run, name).replace('--headed ', ''),
                    self.open_command(run, name, 'https://prod.example.test'),
                    self.open_command(run, name, 'https://qa.example.test@prod.example.test'),
                    self.open_command(run, name) + '; echo unsafe',
                    self.open_command(run, name).replace('--browser=chrome', '--profile=/tmp/x'),
                    'playwright-cli close-all', 'playwright-cli kill-all',
                    'playwright-cli -s=manual close']:
            with self.subTest(cmd=cmd):
                self.pre(cmd, code=2)
        self.pre(self.open_command(run, name), code=2, background=True)

    def test_evidence_and_flags(self):
        run, name = self.start()
        self.post(self.pre(self.open_command(run, name)))
        prefix = f'playwright-cli -s={name} '
        for command in ['screenshot', 'screenshot --filename=../other.png',
                        'screenshot --filename=.qa-evidence/manual.png',
                        'snapshot --session=manual', 'run-code --filename=script.js',
                        'goto https://prod.example.test', 'eval "$(echo unsafe)"']:
            self.pre(prefix + command, code=2)
        self.post(self.pre(prefix + "eval 'el => el.textContent' e5"))
        self.post(self.pre(prefix + 'requests --filter="/api/.*"'))
        self.post(self.pre(prefix + 'video-start .qa-evidence/' + name + '-s01.webm'))
        self.post(self.pre(prefix + 'video-stop'))
        self.post(self.pre(prefix + 'close'))
        self.call('SubagentStop')
        self.assertFalse(run.exists())

    def test_pending_or_failed_close_retains(self):
        run, name = self.start()
        ident = self.pre(self.open_command(run, name))
        self.pre(f'playwright-cli -s={name} close', code=2)
        self.assertIn('deferred', self.call('SubagentStop')['systemMessage'])
        self.assertTrue(run.exists())
        self.post(ident)
        self.post(self.pre(f'playwright-cli -s={name} close'), success=False)
        self.assertIn('deferred', self.call('SubagentStop')['systemMessage'])
        self.assertTrue(run.exists())

    def test_close_result_not_enough_when_session_active(self):
        run, name = self.start()
        self.post(self.pre(self.open_command(run, name)))
        self.post(self.pre(f'playwright-cli -s={name} close'))
        self.list_file.write_text(json.dumps({'browsers': [{'name': name, 'status': 'open'}]}))
        self.assertIn('still active', self.call('SubagentStop')['systemMessage'])
        self.assertTrue(run.exists())

    def test_invalid_list_fails_closed(self):
        run, name = self.start()
        self.list_file.write_text('{"unexpected": []}')
        self.pre(self.open_command(run, name), code=2)
        self.assertTrue(run.exists())

    def test_cleanup_failure_preserves_other_artifacts(self):
        run, name = self.start()
        with patch.object(MODULE.shutil, 'rmtree', side_effect=OSError('simulated cleanup failure')) as remove:
            # The mock must expose the Linux implementation capability.
            remove.avoids_symlink_attacks = True
            response = self.call('SubagentStop', stop_hook_active=True)
            self.assertIn('cleanup deferred', response['systemMessage'])
            self.assertIn(str(run), response['systemMessage'])
        self.assertTrue(run.exists())
        self.assertTrue((self.shared / 'manual.yaml').exists())

    def test_missing_agent_type_and_malformed_payload(self):
        self.invoke({'hook_event_name': 'PreToolUse', 'agent_id': 'a'}, 2)
        self.invoke([], 2)

    def test_invalid_list_at_teardown_retains(self):
        run, name = self.start()
        self.post(self.pre(self.open_command(run, name)))
        self.post(self.pre(f'playwright-cli -s={name} close'))
        self.list_file.write_text('{"unexpected": []}')
        response = self.call('SubagentStop', stop_hook_active=True)
        self.assertIn('cleanup deferred', response['systemMessage'])
        self.assertIn(str(run), response['systemMessage'])
        self.assertTrue(run.exists())

    def test_missing_start_fails_closed(self):
        self.pre('playwright-cli -s=manual close', code=2)

    def test_manual_unchanged(self):
        data = dict(hook_event_name='PreToolUse', cwd=str(self.project), tool_name='Bash',
                    tool_input={'command': 'playwright-cli list'})
        self.assertEqual(self.invoke(data, 0)['hookSpecificOutput']['additionalContext'], 'project rules')
        self.assertFalse(self.root.exists())

    def test_symlink_evidence_refused(self):
        (self.project / '.qa-evidence').symlink_to(self.shared, target_is_directory=True)
        response = self.call('SubagentStart')
        self.assertIn('lifecycle incomplete', response['systemMessage'])
        self.pre('playwright-cli -s=manual close', code=2)
        self.assertTrue((self.shared / 'manual.yaml').exists())

    def test_duplicate_open_flag_refused(self):
        run, name = self.start()
        self.pre(self.open_command(run, name).replace('https://qa.example.test', '--headed'), code=2)
        self.assertIsNone(json.loads((run / 'state.json').read_text())['pending'])

    def test_unexpected_pre_exception_blocks(self):
        run, name = self.start()
        with patch.object(MODULE, 'validate', side_effect=RuntimeError('unexpected')):
            self.pre(self.open_command(run, name), code=2)
        self.assertIsNone(json.loads((run / 'state.json').read_text())['pending'])

    def test_post_error_retains_state_without_forcing_retry(self):
        run, name = self.start()
        ident = self.pre(self.open_command(run, name))
        with patch.object(MODULE, 'save', side_effect=RuntimeError('unexpected')):
            response = self.call('PostToolUse', tool_use_id=ident, tool_response={})
        self.assertIn('lifecycle incomplete', response['systemMessage'])
        self.assertIn(str(run), response['systemMessage'])
        self.assertIn('deferred', self.call('SubagentStop')['systemMessage'])
        self.assertTrue(run.exists())

    def test_matching_permission_denial_releases_only_denied_call(self):
        run, name = self.start()
        ident = self.pre(self.open_command(run, name))
        self.call('PermissionDenied', tool_use_id='other')
        self.pre(self.open_command(run, name), code=2)
        self.call('PermissionDenied', tool_use_id=ident)
        self.post(self.pre(self.open_command(run, name)))
        ident = self.pre(f'playwright-cli -s={name} close')
        self.call('PermissionDenied', tool_use_id=ident)
        self.post(self.pre(f'playwright-cli -s={name} close'))
        self.call('SubagentStop')
        self.assertFalse(run.exists())

    def test_unreported_denial_remains_conservative(self):
        run, name = self.start()
        self.post(self.pre(self.open_command(run, name)))
        self.pre(f'playwright-cli -s={name} snapshot')
        # A deny rule or manual denial may produce no matching hook event.
        self.pre(f'playwright-cli -s={name} close', code=2)
        self.assertIn('deferred', self.call('SubagentStop')['systemMessage'])
        self.assertTrue(run.exists())

    def test_policy_exact_origins_ports_and_production(self):
        policy = MODULE.load_policy(self.project)
        for url in ('https://qa.example.test/a?b=1', 'https://QA.EXAMPLE.TEST:443/',
                    'https://staging.example.test:8443/a', 'https://login.example.test/signin',
                    'http://localhost:3000/', 'http://127.0.0.1:8000/a'):
            with self.subTest(allowed=url):
                MODULE.check_url(url, policy)
        for url in ('https://sub.qa.example.test', 'https://qa.example.test.evil.test',
                    'https://qa.example.test:8443', 'https://staging.example.test',
                    'https://prod.example.test', 'https://sub.prod.example.test',
                    'https://qa.example.test@prod.example.test',
                    'https://qa.example.test:0443', 'https://qa.example.test:',
                    'https://qa.example.test.', 'https://qa.example.test\\@prod.example.test',
                    'https://qa.example.test\n', 'http://qa.example.test',
                    'http://localhost:3001', 'http://127.1:8000', 'http://0x7f000001:8000',
                    'file:///tmp/index.html', 'https://qa.example.test:99999'):
            with self.subTest(refused=url), self.assertRaises(ValueError):
                MODULE.check_url(url, policy)

    def test_missing_or_invalid_policy_fails_closed(self):
        invalid = [None, '{}', '{broken',
                   '{"target_origins":[],"auth_origins":[],"production_hosts":[]}',
                   '{"target_origins":["https://qa.example.test"],"target_origins":["https://prod.example.test"],"auth_origins":[],"production_hosts":[]}',
                   json.dumps(dict(self.policy, target_origins=['https://*.example.test'])),
                   json.dumps(dict(self.policy, target_origins=['https://\u212aa.example.test'])),
                   json.dumps(dict(self.policy, production_hosts=['\u212a.example.test'])),
                   json.dumps(dict(self.policy, target_origins=['https://qa.example.test/path'])),
                   json.dumps(dict(self.policy, target_origins=['http://qa.example.test'])),
                   json.dumps(dict(self.policy, target_origins=['https://sub.prod.example.test'])),
                   json.dumps(dict(self.policy, auth_origins=['https://prod.example.test'])),
                   json.dumps(dict(self.policy, production_hosts=['*.example.test'])),
                   json.dumps(dict(self.policy, auth_origins=['https://qa.example.test'])),
                   json.dumps(dict(self.policy, unexpected=True))]
        for value in invalid:
            with self.subTest(value=value):
                if self.policy_path.exists():
                    self.policy_path.unlink()
                if value is not None:
                    self.policy_path.write_text(value)
                self.assertIn('lifecycle incomplete', self.call('SubagentStart')['systemMessage'])
                self.assertFalse(list(self.root.glob('*/state.json')))
                self.pre('playwright-cli -s=manual close', code=2)

    def test_symlink_policy_refused(self):
        outside = self.base / 'outside.json'
        outside.write_text(json.dumps(self.policy))
        self.policy_path.unlink()
        self.policy_path.symlink_to(outside)
        self.assertIn('lifecycle incomplete', self.call('SubagentStart')['systemMessage'])
        self.assertFalse(list(self.root.glob('*/state.json')))

    def test_policy_pinned_and_close_survives_removal(self):
        run, name = self.start()
        self.post(self.pre(self.open_command(run, name)))
        prefix = f'playwright-cli -s={name} '
        self.post(self.pre(prefix + 'goto https://login.example.test/signin'))
        self.post(self.pre(prefix + 'tab-new http://localhost:3000'))
        self.pre(prefix + 'goto https://other.example.test', code=2)
        self.pre(prefix + 'tab-new https://prod.example.test', code=2)
        self.policy_path.write_text(json.dumps(dict(self.policy,
            target_origins=self.policy['target_origins'] + ['https://other.example.test'])))
        self.pre(prefix + 'goto https://other.example.test', code=2)
        self.pre(prefix + 'snapshot', code=2)
        self.policy_path.unlink()
        self.pre(prefix + 'goto https://qa.example.test', code=2)
        self.post(self.pre(prefix + 'close'))
        self.call('SubagentStop')
        self.assertFalse(run.exists())

    def test_semantically_unchanged_policy_keeps_batch(self):
        run, name = self.start()
        self.policy_path.write_text(json.dumps(dict(self.policy,
            target_origins=list(reversed(self.policy['target_origins'])) + ['https://qa.example.test:443/'])))
        self.post(self.pre(self.open_command(run, name)))
        self.post(self.pre(f'playwright-cli -s={name} close'))
        self.call('SubagentStop')
        self.assertFalse(run.exists())

    def test_plugin_namespaced_agent_lifecycle(self):
        self.env['CLAUDE_PLUGIN_ROOT'] = str(self.base / 'plugin with spaces')
        self.agent_type = 'harness:qa-agent'
        self.test_normal_cleanup_preserves_evidence_and_manual()

    def test_plugin_without_policy_cannot_fall_back_to_manual(self):
        self.env['CLAUDE_PLUGIN_ROOT'] = str(self.base / 'plugin')
        self.agent_type = 'harness:qa-agent'
        self.policy_path.unlink()
        (self.project / '.claude/hook-rules/qa-browser.md').unlink()
        self.assertIn('lifecycle incomplete', self.call('SubagentStart')['systemMessage'])
        self.pre('playwright-cli -s=manual close', code=2)
        self.assertFalse(list(self.root.glob('*/state.json')))

    def test_plugin_manual_in_unconfigured_project_is_unchanged(self):
        self.env['CLAUDE_PLUGIN_ROOT'] = str(self.base / 'plugin')
        self.policy_path.unlink()
        (self.project / '.claude/hook-rules/qa-browser.md').unlink()
        self.assertEqual(self.invoke(dict(hook_event_name='PreToolUse',
            tool_name='Bash', tool_input={'command': 'playwright-cli list'}), 0), {})
        self.assertFalse(self.root.exists())

    def test_plugin_configured_project_missing_guidance_blocks(self):
        self.env['CLAUDE_PLUGIN_ROOT'] = str(self.base / 'plugin')
        (self.project / '.claude/hook-rules/qa-browser.md').unlink()
        self.invoke(dict(hook_event_name='PreToolUse',
            tool_name='Bash', tool_input={'command': 'playwright-cli list'}), 2)

    def test_manual_guidance_does_not_require_managed_policy(self):
        self.policy_path.unlink()
        self.test_manual_unchanged()


if __name__ == '__main__':
    unittest.main(verbosity=2)
