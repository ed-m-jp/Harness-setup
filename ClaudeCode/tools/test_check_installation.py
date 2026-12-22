"""Local Git/installation fixtures, no Claude Code or network access."""
import json
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest

from check_installation import audit, inventory, main, reviewer_status
from unittest.mock import patch
from contextlib import redirect_stdout, redirect_stderr
from io import StringIO


class InstallationTest(unittest.TestCase):
    def setUp(self):
        self.tmp = TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.repo = self.root / 'repo'
        self.source = self.repo / 'ClaudeCode'
        self.config = self.root / 'config'
        self.bin = self.root / 'bin'
        for path in (self.source, self.config, self.bin):
            path.mkdir(parents=True)
        self.git('init', '-q')
        self.reference = {'hooks': {}, 'model': 'opus', 'effortLevel': 'high',
                          'modelSettings': {}, 'permissions': {'defaultMode': 'plan', 'deny': ['Bash(example)']}}
        for event, script, extra in [('PreToolUse', 'guard-branch-pr-create.sh', {}),
                                     ('PostToolUse', 'pr-watch.sh', {'asyncRewake': True}),
                                     ('PostToolUseFailure', 'pr-watch.sh', {'asyncRewake': True}),
                                     ('SessionEnd', 'pr-watch-session-end.sh', {})]:
            hook = {'type': 'command', 'command': 'bash "$HOME/.claude/hooks/' + script + '"', **extra}
            self.reference['hooks'][event] = [{'hooks': [hook], **({'matcher': 'Bash'} if event != 'SessionEnd' else {})}]
        self.files = {'CLAUDE.md': 'current', 'MEMORY.md': 'index', 'memory/note.md': 'note',
                      'skills/demo/SKILL.md': 'entry', 'skills/demo/grimoire/details.md': 'new details',
                      'agents/demo.md': 'agent', 'hooks/pr-watch.sh': 'new watcher',
                      'hooks/pr-watch-session-end.sh': 'end', 'hooks/guard-branch-pr-create.sh': 'guard',
                      'hooks/qa-browser-lifecycle.py': 'browser', 'hooks/pr-watch-test.sh': 'fixture',
                      'bin/devsync': 'sync'}
        for rel, content in self.files.items():
            self.write(self.source / rel, content)
        self.write(self.source / 'settings.json', json.dumps(self.reference))
        self.write(self.source / 'hooks/pr-watch.sh', 'old watcher')
        self.write(self.source / 'skills/pr-review-panel/SKILL.md', 'retired')
        self.write(self.source / 'hooks/pr-default-reviewers.sh', 'retired')
        self.old = self.commit('old')
        self.write(self.source / 'hooks/pr-watch.sh', 'new watcher')
        (self.source / 'skills/pr-review-panel/SKILL.md').unlink()
        (self.source / 'hooks/pr-default-reviewers.sh').unlink()
        self.current = self.commit('current')
        for rel, content in self.files.items():
            if rel in ('bin/devsync', 'hooks/pr-watch-test.sh', 'hooks/qa-browser-lifecycle.py'):
                continue
            self.write(self.config / rel, content)
        self.write_settings(self.reference)

    def git(self, *args):
        return subprocess.check_output(['git', '-C', str(self.repo), *args], text=True).strip()

    def commit(self, msg):
        self.git('add', '-A')
        self.git('-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid', 'commit', '-qm', msg)
        return self.git('rev-parse', 'HEAD')

    @staticmethod
    def write(path, content):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding='utf-8')

    def write_settings(self, data):
        self.write(self.config / 'settings.json', json.dumps(data))

    def report(self, **kwargs):
        return audit(self.repo, self.current, kwargs.pop('previous', [self.old]), self.config, self.bin,
                     env=kwargs.pop('env', {}), **kwargs)

    def findings(self, **kwargs):
        return {x['item']: x['status'] for x in self.report(**kwargs)['findings']}

    def test_matching_installation_optional_components_and_pinned_source(self):
        self.write(self.source / 'hooks/pr-watch.sh', 'uncommitted source edit')
        report = self.report()
        self.assertEqual(report['reference_sha'], self.current)
        self.assertEqual(report['comparison_shas'], [self.old])
        self.assertEqual(set(report['counts']), {'match', 'optional_missing', 'not_configured'})
        self.assertEqual(self.findings(require_browser=True, require_devsync=True)['hooks/qa-browser-lifecycle.py'], 'missing')
        self.assertEqual(self.findings(require_devsync=True)['bin/devsync'], 'missing')

    def test_missing_reference_old_and_modified_retired(self):
        self.write(self.config / 'hooks/pr-watch.sh', 'old watcher')
        self.write(self.config / 'CLAUDE.md', 'local-only-secret')
        (self.config / 'skills/demo/grimoire/details.md').unlink()
        self.write(self.config / 'skills/pr-review-panel/SKILL.md', 'retired')
        # Intermediate-only retired skill, absent from both comparison trees.
        self.write(self.config / 'skills/grilling/SKILL.md', 'retired')
        self.write(self.config / 'skills/light-task-runner/SKILL.md', 'locally modified old skill')
        self.write(self.config / 'skills/private-tool/SKILL.md', 'unrelated-secret')
        report = self.report()
        items = {x['item']: x['status'] for x in report['findings']}
        self.assertEqual(items['hooks/pr-watch.sh'], 'matches_previous')
        self.assertEqual(items['CLAUDE.md'], 'different')
        self.assertEqual(items['skills/demo/grimoire/details.md'], 'missing')
        self.assertEqual(items['skills/pr-review-panel'], 'retired_present')
        self.assertEqual(items['skills/grilling'], 'retired_present')
        self.assertEqual(items['skills/light-task-runner'], 'retired_present')
        self.assertEqual((self.config / 'skills/light-task-runner/SKILL.md').read_text(), 'locally modified old skill')
        self.assertEqual((self.config / 'skills/grilling/SKILL.md').read_text(), 'retired')
        self.assertNotIn('secret', json.dumps(report))
        self.assertNotIn('private-tool', json.dumps(report))
        self.assertEqual((self.config / 'CLAUDE.md').read_text(), 'local-only-secret')

    def test_symlink_and_nonregular_file_refused(self):
        outside = self.root / 'outside'
        self.write(outside / 'details.md', 'outside-secret')
        folder = self.config / 'skills/demo/grimoire'
        (folder / 'details.md').unlink()
        folder.rmdir()
        folder.symlink_to(outside, target_is_directory=True)
        (self.config / 'CLAUDE.md').unlink()
        os.mkfifo(self.config / 'CLAUDE.md')
        items = self.findings()
        self.assertEqual(items['skills/demo/grimoire/details.md'], 'unsafe')
        self.assertEqual(items['CLAUDE.md'], 'unsafe')
        self.assertEqual((outside / 'details.md').read_text(), 'outside-secret')

    def test_hook_changes_duplicates_and_retired_registration(self):
        config = json.loads(json.dumps(self.reference))
        config['hooks']['PostToolUse'][0]['hooks'][0]['asyncRewake'] = False
        config['hooks']['PostToolUseFailure'][0]['hooks'].append(dict(config['hooks']['PostToolUseFailure'][0]['hooks'][0]))
        config['hooks']['PostToolUse'][0]['hooks'].append({'command': 'bash /private/pr-default-reviewers.sh'})
        config['hooks']['Other'] = [{'hooks': [{'command': 'local-private-hook'}]}]
        config['permissions']['deny'].append('local-private-deny')
        self.write_settings(config)
        items = self.findings()
        self.assertEqual(items['settings:hook:pr-watch.sh'], 'different')
        self.assertEqual(items['settings:retired-hook:pr-default-reviewers.sh'], 'retired_present')
        self.assertEqual(items['settings:hook:pr-watch-session-end.sh'], 'match')
        self.assertEqual(items['settings:permissions.deny'], 'match')
        self.assertNotIn('private', json.dumps(self.report()))
        self.assertEqual(json.loads((self.config / 'settings.json').read_text()), config)

    def test_reviewer_defaults_private_and_incomplete(self):
        self.reference['env'] = {'PR_DEFAULT_REVIEWERS_OWNER': 'privateowner', 'PR_DEFAULT_REVIEWERS': 'privateuser'}
        self.write_settings(self.reference)
        env = {'PR_DEFAULT_REVIEWERS_OWNER': 'privateowner'}
        report = self.report(env=env)
        items = {x['item']: x['status'] for x in report['findings']}
        self.assertEqual(items['reviewer-defaults:settings.env'], 'configured')
        self.assertEqual(items['reviewer-defaults:process-env'], 'incomplete')
        self.assertNotIn('private', json.dumps(report))
        self.assertEqual(reviewer_status({'PR_DEFAULT_REVIEWERS_OWNER': 'owner', 'PR_DEFAULT_REVIEWERS': 'a,A'}), 'invalid')
        self.assertEqual(reviewer_status({}), 'not_configured')

    def test_missing_historical_revision_not_silent(self):
        report = self.report(previous=['nonexistent-revision'])
        self.assertEqual(report['unavailable_comparisons'], 1)
        self.assertEqual(report['comparison_shas'], [])
        self.assertEqual(self.findings()['hooks/pr-watch.sh'], 'match')

    def test_invalid_settings_and_devsync_mode(self):
        self.write(self.config / 'settings.json', '{"hooks":{},"hooks":{}}')
        self.write(self.bin / 'devsync', 'sync')
        items = self.findings(require_devsync=True)
        self.assertEqual(items['settings.json'], 'unsafe')
        self.assertEqual(items['bin/devsync'], 'match')
        self.assertEqual(items['bin/devsync:executable'], 'different')
        (self.bin / 'devsync').chmod(0o700)
        self.assertNotIn('bin/devsync:executable', self.findings(require_devsync=True))

    def test_read_only_and_settings_drift(self):
        config = json.loads(json.dumps(self.reference))
        config['permissions']['defaultMode'] = 'default'
        config['permissions']['deny'] = []
        self.write_settings(config)
        def snapshot():
            return {str(p.relative_to(self.config)): (p.read_bytes(), p.stat().st_mode, p.stat().st_mtime_ns)
                    for p in self.config.rglob('*') if p.is_file()}
        before = snapshot()
        items = self.findings()
        self.assertEqual(items['settings:permissions.defaultMode'], 'different')
        self.assertEqual(items['settings:permissions.deny'], 'different')
        self.assertEqual(snapshot(), before)
        (self.config / 'settings.json').unlink()
        items = self.findings()
        self.assertEqual(items['settings.json'], 'missing')
        self.assertNotIn('settings:hook:pr-watch.sh', items)

    def test_cli_exit_codes(self):
        good = self.report()
        with patch('check_installation.audit', return_value=good), redirect_stdout(StringIO()):
            self.assertEqual(main([]), 0)
        with patch('check_installation.audit', return_value=dict(good, unavailable_comparisons=1)), redirect_stdout(StringIO()):
            self.assertEqual(main([]), 1)
        with patch('check_installation.audit', side_effect=ValueError('private data')), redirect_stderr(StringIO()) as err:
            self.assertEqual(main([]), 2)
            self.assertNotIn('private', err.getvalue())


if __name__ == '__main__':
    unittest.main()
