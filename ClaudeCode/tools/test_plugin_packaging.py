"""Static plugin contracts plus isolated branch guard fixtures; no Claude or network."""
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class PluginPackaging(unittest.TestCase):
    def test_native_layout(self):
        manifest = json.loads((ROOT / '.claude-plugin/plugin.json').read_text())
        self.assertEqual(manifest['name'], 'harness')
        self.assertFalse(manifest['defaultEnabled'])
        self.assertNotIn('version', manifest)
        market = json.loads((ROOT.parent / '.claude-plugin/marketplace.json').read_text())
        self.assertEqual(market['plugins'][0]['source'], './ClaudeCode')
        self.assertEqual(market['plugins'][0]['name'], manifest['name'])
        self.assertNotIn('version', market['plugins'][0])
        self.assertEqual(len(list(ROOT.glob('skills/*/SKILL.md'))), 21)
        handoff = ROOT / 'skills/handoff/SKILL.md'
        self.assertTrue(handoff.is_file())
        fields = handoff.read_text().split('---')[1]
        self.assertRegex(fields, r'(?m)^name: handoff
        routing = ROOT / 'skills/who-should-it-be/SKILL.md'
        self.assertTrue(routing.is_file())
        self.assertIn('\nname: who-should-it-be\n', routing.read_text())
        self.assertFalse((ROOT / 'skills/personas').exists())
        self.assertEqual(len(list(ROOT.glob('agents/*.md'))), 8)
        self.assertFalse((ROOT / 'settings.json').exists())
        for name in ('local/settings.example.json', 'projectSetting/settings.json'):
            self.assertNotIn('hooks', json.loads((ROOT / name).read_text()))
        settings = json.loads((ROOT / 'local/settings.example.json').read_text())
        self.assertEqual(settings['attribution'], {'commit': '', 'pr': ''})

    def test_model_allocation(self):
        assignments = {
            'pr-reviewer-code': ('claude-opus-5-6', 'high'),
            'pr-reviewer-logic': ('claude-opus-5-6', 'high'),
            'pr-reviewer-security': ('claude-opus-5-6', 'high'),
            'pr-reviewer-bigo': ('claude-opus-5-6', 'high'),
            'pr-reviewer-edgecase': ('claude-sonnet-5-6', 'high'),
            'pr-reviewer-adversary': ('fable', 'high'),
            'qa-agent': ('claude-sonnet-5-6', 'medium'),
            'qa-agent-non-browser': ('claude-sonnet-5-6', 'medium'),
        }
        for name, (model, effort) in assignments.items():
            fields = (ROOT / 'agents' / (name + '.md')).read_text().split('---')[1]
            self.assertRegex(fields, r'(?m)^model: ' + re.escape(model) + r'$')
            self.assertRegex(fields, r'(?m)^effort: ' + effort + r'$')
        settings = json.loads((ROOT / 'local/settings.example.json').read_text())
        self.assertEqual(settings['model'], 'claude-opus-5-6')
        self.assertEqual(settings['modelSettings']['claude-opus-5-6']['effortLevel'], 'high')
        self.assertEqual(settings['modelSettings']['claude-sonnet-5-6']['effortLevel'], 'medium')
        self.assertNotIn('CLAUDE_CODE_SUBAGENT_MODEL_FORCE', settings.get('env', {}))
        self.assertNotIn('CLAUDE_CODE_EFFORT_LEVEL', settings.get('env', {}))

    def test_native_hooks(self):
        data = json.loads((ROOT / 'hooks/hooks.json').read_text())['hooks']
        actual = []
        for event, groups in data.items():
            for group in groups:
                for hook in group['hooks']:
                    match = re.fullmatch(r'(?:bash|python3) "\$\{CLAUDE_PLUGIN_ROOT\}/(hooks/[^"]+)"', hook['command'])
                    self.assertIsNotNone(match, hook['command'])
                    self.assertTrue((ROOT / match[1]).is_file())
                    actual.append((event, group.get('matcher'), hook.get('if'), match[1]))
                    if match[1].endswith('qa-browser-lifecycle.py') and event == 'PreToolUse':
                        self.assertEqual(hook['onFailure'], 'block')
        self.assertEqual(len(actual), 11)
        self.assertEqual(len(set(actual)), len(actual))
        for event in ('SubagentStart', 'SubagentStop'):
            self.assertTrue(any(e == event and re.fullmatch(m, 'harness:qa-agent')
                                for e, m, _, _ in actual if m))

    def test_guard_uses_exact_plugin_path(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / 'plugin with spaces'
            transcript = Path(tmp) / 'transcript.jsonl'
            env = dict(os.environ, HOME=tmp, CLAUDE_PLUGIN_ROOT=str(root))
            marker = 'Base directory for this skill: ' + str(root / 'skills/create-pr')
            payload = json.dumps({'tool_input': {'command': 'gh pr create --draft'},
                                  'transcript_path': str(transcript)})
            def call(text, role='user'):
                transcript.write_text(json.dumps({'type': role, 'message': {'content': [
                    {'type': 'text', 'text': text}]}}) + '\n')
                out = subprocess.run(['bash', str(ROOT / 'hooks/guard-branch-pr-create.sh')],
                                     input=payload, text=True, capture_output=True, env=env, check=True)
                return json.loads(out.stdout) if out.stdout else {}
            for text, role in ((str(Path(tmp) / '.claude/skills/create-pr'), 'user'),
                               (marker + '-other\nbody', 'user'),
                               (marker + '\nbody', 'assistant')):
                self.assertEqual(call(text, role)['hookSpecificOutput']['permissionDecision'], 'deny')
            self.assertEqual(call(marker + '\nbody'), {})


if __name__ == '__main__':
    unittest.main(verbosity=2)
)
        self.assertRegex(fields, r'(?m)^disable-model-invocation: true
        routing = ROOT / 'skills/who-should-it-be/SKILL.md'
        self.assertTrue(routing.is_file())
        self.assertIn('\nname: who-should-it-be\n', routing.read_text())
        self.assertFalse((ROOT / 'skills/personas').exists())
        self.assertEqual(len(list(ROOT.glob('agents/*.md'))), 8)
        self.assertFalse((ROOT / 'settings.json').exists())
        for name in ('local/settings.example.json', 'projectSetting/settings.json'):
            self.assertNotIn('hooks', json.loads((ROOT / name).read_text()))
        settings = json.loads((ROOT / 'local/settings.example.json').read_text())
        self.assertEqual(settings['attribution'], {'commit': '', 'pr': ''})

    def test_model_allocation(self):
        assignments = {
            'pr-reviewer-code': ('claude-opus-5-6', 'high'),
            'pr-reviewer-logic': ('claude-opus-5-6', 'high'),
            'pr-reviewer-security': ('claude-opus-5-6', 'high'),
            'pr-reviewer-bigo': ('claude-opus-5-6', 'high'),
            'pr-reviewer-edgecase': ('claude-sonnet-5-6', 'high'),
            'pr-reviewer-adversary': ('fable', 'high'),
            'qa-agent': ('claude-sonnet-5-6', 'medium'),
            'qa-agent-non-browser': ('claude-sonnet-5-6', 'medium'),
        }
        for name, (model, effort) in assignments.items():
            fields = (ROOT / 'agents' / (name + '.md')).read_text().split('---')[1]
            self.assertRegex(fields, r'(?m)^model: ' + re.escape(model) + r'$')
            self.assertRegex(fields, r'(?m)^effort: ' + effort + r'$')
        settings = json.loads((ROOT / 'local/settings.example.json').read_text())
        self.assertEqual(settings['model'], 'claude-opus-5-6')
        self.assertEqual(settings['modelSettings']['claude-opus-5-6']['effortLevel'], 'high')
        self.assertEqual(settings['modelSettings']['claude-sonnet-5-6']['effortLevel'], 'medium')
        self.assertNotIn('CLAUDE_CODE_SUBAGENT_MODEL_FORCE', settings.get('env', {}))
        self.assertNotIn('CLAUDE_CODE_EFFORT_LEVEL', settings.get('env', {}))

    def test_native_hooks(self):
        data = json.loads((ROOT / 'hooks/hooks.json').read_text())['hooks']
        actual = []
        for event, groups in data.items():
            for group in groups:
                for hook in group['hooks']:
                    match = re.fullmatch(r'(?:bash|python3) "\$\{CLAUDE_PLUGIN_ROOT\}/(hooks/[^"]+)"', hook['command'])
                    self.assertIsNotNone(match, hook['command'])
                    self.assertTrue((ROOT / match[1]).is_file())
                    actual.append((event, group.get('matcher'), hook.get('if'), match[1]))
                    if match[1].endswith('qa-browser-lifecycle.py') and event == 'PreToolUse':
                        self.assertEqual(hook['onFailure'], 'block')
        self.assertEqual(len(actual), 11)
        self.assertEqual(len(set(actual)), len(actual))
        for event in ('SubagentStart', 'SubagentStop'):
            self.assertTrue(any(e == event and re.fullmatch(m, 'harness:qa-agent')
                                for e, m, _, _ in actual if m))

    def test_guard_uses_exact_plugin_path(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / 'plugin with spaces'
            transcript = Path(tmp) / 'transcript.jsonl'
            env = dict(os.environ, HOME=tmp, CLAUDE_PLUGIN_ROOT=str(root))
            marker = 'Base directory for this skill: ' + str(root / 'skills/create-pr')
            payload = json.dumps({'tool_input': {'command': 'gh pr create --draft'},
                                  'transcript_path': str(transcript)})
            def call(text, role='user'):
                transcript.write_text(json.dumps({'type': role, 'message': {'content': [
                    {'type': 'text', 'text': text}]}}) + '\n')
                out = subprocess.run(['bash', str(ROOT / 'hooks/guard-branch-pr-create.sh')],
                                     input=payload, text=True, capture_output=True, env=env, check=True)
                return json.loads(out.stdout) if out.stdout else {}
            for text, role in ((str(Path(tmp) / '.claude/skills/create-pr'), 'user'),
                               (marker + '-other\nbody', 'user'),
                               (marker + '\nbody', 'assistant')):
                self.assertEqual(call(text, role)['hookSpecificOutput']['permissionDecision'], 'deny')
            self.assertEqual(call(marker + '\nbody'), {})


if __name__ == '__main__':
    unittest.main(verbosity=2)
)
        routing = ROOT / 'skills/who-should-it-be/SKILL.md'
        self.assertTrue(routing.is_file())
        self.assertIn('\nname: who-should-it-be\n', routing.read_text())
        self.assertFalse((ROOT / 'skills/personas').exists())
        self.assertEqual(len(list(ROOT.glob('agents/*.md'))), 8)
        self.assertFalse((ROOT / 'settings.json').exists())
        for name in ('local/settings.example.json', 'projectSetting/settings.json'):
            self.assertNotIn('hooks', json.loads((ROOT / name).read_text()))
        settings = json.loads((ROOT / 'local/settings.example.json').read_text())
        self.assertEqual(settings['attribution'], {'commit': '', 'pr': ''})

    def test_model_allocation(self):
        assignments = {
            'pr-reviewer-code': ('claude-opus-5-6', 'high'),
            'pr-reviewer-logic': ('claude-opus-5-6', 'high'),
            'pr-reviewer-security': ('claude-opus-5-6', 'high'),
            'pr-reviewer-bigo': ('claude-opus-5-6', 'high'),
            'pr-reviewer-edgecase': ('claude-sonnet-5-6', 'high'),
            'pr-reviewer-adversary': ('fable', 'high'),
            'qa-agent': ('claude-sonnet-5-6', 'medium'),
            'qa-agent-non-browser': ('claude-sonnet-5-6', 'medium'),
        }
        for name, (model, effort) in assignments.items():
            fields = (ROOT / 'agents' / (name + '.md')).read_text().split('---')[1]
            self.assertRegex(fields, r'(?m)^model: ' + re.escape(model) + r'$')
            self.assertRegex(fields, r'(?m)^effort: ' + effort + r'$')
        settings = json.loads((ROOT / 'local/settings.example.json').read_text())
        self.assertEqual(settings['model'], 'claude-opus-5-6')
        self.assertEqual(settings['modelSettings']['claude-opus-5-6']['effortLevel'], 'high')
        self.assertEqual(settings['modelSettings']['claude-sonnet-5-6']['effortLevel'], 'medium')
        self.assertNotIn('CLAUDE_CODE_SUBAGENT_MODEL_FORCE', settings.get('env', {}))
        self.assertNotIn('CLAUDE_CODE_EFFORT_LEVEL', settings.get('env', {}))

    def test_native_hooks(self):
        data = json.loads((ROOT / 'hooks/hooks.json').read_text())['hooks']
        actual = []
        for event, groups in data.items():
            for group in groups:
                for hook in group['hooks']:
                    match = re.fullmatch(r'(?:bash|python3) "\$\{CLAUDE_PLUGIN_ROOT\}/(hooks/[^"]+)"', hook['command'])
                    self.assertIsNotNone(match, hook['command'])
                    self.assertTrue((ROOT / match[1]).is_file())
                    actual.append((event, group.get('matcher'), hook.get('if'), match[1]))
                    if match[1].endswith('qa-browser-lifecycle.py') and event == 'PreToolUse':
                        self.assertEqual(hook['onFailure'], 'block')
        self.assertEqual(len(actual), 11)
        self.assertEqual(len(set(actual)), len(actual))
        for event in ('SubagentStart', 'SubagentStop'):
            self.assertTrue(any(e == event and re.fullmatch(m, 'harness:qa-agent')
                                for e, m, _, _ in actual if m))

    def test_guard_uses_exact_plugin_path(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / 'plugin with spaces'
            transcript = Path(tmp) / 'transcript.jsonl'
            env = dict(os.environ, HOME=tmp, CLAUDE_PLUGIN_ROOT=str(root))
            marker = 'Base directory for this skill: ' + str(root / 'skills/create-pr')
            payload = json.dumps({'tool_input': {'command': 'gh pr create --draft'},
                                  'transcript_path': str(transcript)})
            def call(text, role='user'):
                transcript.write_text(json.dumps({'type': role, 'message': {'content': [
                    {'type': 'text', 'text': text}]}}) + '\n')
                out = subprocess.run(['bash', str(ROOT / 'hooks/guard-branch-pr-create.sh')],
                                     input=payload, text=True, capture_output=True, env=env, check=True)
                return json.loads(out.stdout) if out.stdout else {}
            for text, role in ((str(Path(tmp) / '.claude/skills/create-pr'), 'user'),
                               (marker + '-other\nbody', 'user'),
                               (marker + '\nbody', 'assistant')):
                self.assertEqual(call(text, role)['hookSpecificOutput']['permissionDecision'], 'deny')
            self.assertEqual(call(marker + '\nbody'), {})


if __name__ == '__main__':
    unittest.main(verbosity=2)
