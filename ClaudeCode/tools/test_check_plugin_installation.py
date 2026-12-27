"""Disposable local fixture tests for plugin inventory; no Claude or network."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from check_plugin_installation import audit, PLUGIN


class PluginInstallation(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        root = Path(self.tmp.name)
        self.repo, self.plugin, self.config, self.project = (
            root / name for name in ('source', 'plugin', 'config', 'project'))
        for path in (self.repo, self.plugin, self.config, self.project):
            path.mkdir()
        files = {'.claude-plugin/plugin.json': '{"name":"harness"}\n',
                 'hooks/hooks.json': '{"hooks":{}}\n',
                 'hooks/guard-branch-pr-create.py': '# fixture\n',
                 'skills/why/SKILL.md': '# Why\n',
                 'agents/pr-reviewer.md': '# Reviewer\n',
                 'CLAUDE.md': '@MEMORY.md\n',
                 'MEMORY.md': '# Memory\n',
                 'memory/example.md': '# Note\n'}
        for rel, content in files.items():
            self.write(self.repo / 'ClaudeCode' / rel, content)
            target = self.config if rel in ('CLAUDE.md', 'MEMORY.md') or rel.startswith('memory/') else self.plugin
            self.write(target / rel, content)
        self.git('init', '-q')
        self.git('add', 'ClaudeCode')
        self.git('-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid',
                 '-c', 'commit.gpgsign=false', 'commit', '-qm', 'fixture')
        self.write(self.config / 'settings.json', json.dumps({
            'enabledPlugins': {PLUGIN: True}, 'attribution': False,
            'env': {'TEST_SECRET': 'never-print-this-fixture-value'}}))

    def git(self, *args):
        return subprocess.run(['git', '-C', str(self.repo), *args], check=True,
                              capture_output=True, text=True).stdout

    @staticmethod
    def write(path, content):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding='utf-8')

    def run_audit(self):
        with patch('check_plugin_installation.shutil.which', return_value='/fixture/bin'):
            return audit(self.repo, 'HEAD', self.plugin, self.config, self.project)

    def test_matching_files_are_not_runtime_proof(self):
        result = self.run_audit()
        self.assertFalse(result['review_required'])
        self.assertTrue(result['local_policy']['memory_import_declared'])
        self.assertEqual(result['configuration_layers']['user']['attribution'], 'false')
        self.assertEqual(result['runtime_state']['effective_attribution'], 'unknown')
        self.assertEqual(result['runtime_state']['loaded_plugin_revision'], 'unknown')
        self.assertNotIn('never-print-this-fixture-value', json.dumps(result))

    def test_drift_extra_skill_and_potential_duplicate(self):
        self.write(self.plugin / 'skills/why/SKILL.md', '# Changed\n')
        self.write(self.plugin / 'skills/old/SKILL.md', '# Old\n')
        self.write(self.config / 'CLAUDE.md', '# Local policy\n')
        self.write(self.project / '.claude/settings.json', json.dumps({'hooks': {
            'PreToolUse': [{'matcher': 'Bash', 'hooks': [
                {'type': 'command', 'command': 'bash /local/guard-branch-pr-create.sh'}]}]}}))
        result = self.run_audit()
        self.assertTrue(result['review_required'])
        self.assertEqual(result['selected_runtime_files']['skills/why/SKILL.md'], 'different')
        self.assertEqual(result['unexpected_skill_or_agent_entries'], ['skills/old/SKILL.md'])
        self.assertTrue(result['possible_duplicate_registrations'])
        self.assertEqual(result['local_policy']['CLAUDE.md'], 'different')

    def test_missing_file_symlink_and_invalid_settings(self):
        (self.plugin / 'hooks/guard-branch-pr-create.py').unlink()
        path = self.plugin / 'agents/pr-reviewer.md'
        path.unlink()
        path.symlink_to(self.config / 'memory/example.md')
        self.write(self.config / 'settings.json', '{"attribution":false,"attribution":true}')
        result = self.run_audit()
        self.assertTrue(result['review_required'])
        self.assertEqual(result['selected_runtime_files']['hooks/guard-branch-pr-create.py'], 'missing')
        self.assertEqual(result['selected_runtime_files']['agents/pr-reviewer.md'], 'unreadable')
        self.assertEqual(result['configuration_layers']['user']['status'], 'unreadable')

    def test_explicit_disable_or_attribution_conflict_requires_review(self):
        self.write(self.project / '.claude/settings.json',
                   json.dumps({'enabledPlugins': {PLUGIN: False}, 'attribution': True}))
        self.assertTrue(self.run_audit()['review_required'])


if __name__ == '__main__':
    unittest.main()
