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
        self.assertEqual(len(list(ROOT.glob('skills/*/SKILL.md'))), 23)
        handoff = ROOT / 'skills/handoff/SKILL.md'
        self.assertTrue(handoff.is_file())
        fields = handoff.read_text().split('---')[1]
        self.assertRegex(fields, r'(?m)^name: handoff$')
        self.assertRegex(fields, r'(?m)^disable-model-invocation: true$')
        routing = ROOT / 'skills/who-should-it-be/SKILL.md'
        self.assertTrue(routing.is_file())
        self.assertIn('\nname: who-should-it-be\n', routing.read_text())
        self.assertFalse((ROOT / 'skills/personas').exists())
        self.assertEqual({p.stem for p in ROOT.glob('agents/*.md')},
                         {'pr-reviewer', 'pr-reviewer-adversary', 'qa-agent', 'qa-agent-non-browser'})
        self.assertFalse((ROOT / 'settings.json').exists())
        for name in ('local/settings.example.json', 'projectSetting/settings.json'):
            self.assertNotIn('hooks', json.loads((ROOT / name).read_text()))
        settings = json.loads((ROOT / 'local/settings.example.json').read_text())
        self.assertIs(settings['attribution'], False)

    def test_readability_and_rationale_contracts(self):
        skills = ROOT / 'skills'
        for name in ('less-is-more', 'why'):
            skill = skills / name / 'SKILL.md'
            self.assertTrue(skill.is_file())
            self.assertIn('\nname: ' + name + '\n', skill.read_text())
        for name in ('pimp-my-code', 'create-pr', 'pr-watch-handler'):
            text = (skills / name / 'SKILL.md').read_text()
            self.assertIn('harness:less-is-more PASS', text)
            self.assertIn('invoke the actual native fork', text)
            self.assertIn('Never self-certify', text)
        readability = (skills / 'less-is-more/SKILL.md').read_text()
        self.assertIn('uncommented', readability)
        self.assertIn('harness:why', readability)
        fields = readability.split('---')[1]
        for field in ('context: fork', 'agent: harness:pr-reviewer',
                      'model: claude-sonnet-5-6', 'effort: high', 'background: false'):
            self.assertRegex(fields, r'(?m)^' + re.escape(field) + r'$')
        self.assertIn('$ARGUMENTS', readability)
        self.assertIn('No edits, tests, posts, delegation or memory writes', readability)
        self.assertIn('introduced or worsened violations', readability)
        self.assertIn('subjective naming preferences', readability)
        reviewer = (ROOT / 'agents/pr-reviewer.md').read_text()
        self.assertIn('Explicit readability mode:', reviewer)
        self.assertFalse((skills / 'no-comments').exists())
        self.assertNotIn('/skills/less-is-more/SKILL.md', reviewer)
        self.assertIn('redundant guards on validated paths', readability)
        self.assertIn('type-system bypasses', readability)
        self.assertIn('preserve required boundary validation', readability)
        why = (skills / 'why/SKILL.md').read_text()
        for field in ('context: fork', 'agent: Explore', 'model: claude-sonnet-5-6',
                      'effort: high', 'background: false',
                      'disallowed-tools: Write Edit NotebookEdit Agent'):
            self.assertRegex(why.split('---')[1], r'(?m)^' + re.escape(field) + r'$')
        self.assertIn('$ARGUMENTS', why)
        self.assertIn('no arbitrary execution, edits, posts, delegation', why)
        self.assertIn('~/.claude/CLAUDE.md', why)
        self.assertIn('Exclude secrets, local configuration and unrelated private data', why)
        self.assertIn('Missing material authority or policy: stop', why)
        self.assertNotRegex(reviewer.split('---')[1], r'(?m)^skills:')
        routing = (skills / 'who-should-it-be/SKILL.md').read_text()
        self.assertIn('Readability: invoke the native forked harness:less-is-more skill', routing)
        self.assertIn('Historical rationale: invoke native forked harness:why', routing)

    def test_review_domains(self):
        review = ROOT / 'skills/pull-request-review'
        domains = review / 'grimoire/domains'
        self.assertEqual({p.stem for p in domains.glob('*.md')},
                         {'code', 'logic', 'security', 'bigo', 'edgecase'})
        fields = (ROOT / 'agents/pr-reviewer.md').read_text().split('---')[1]
        self.assertRegex(fields, r'(?m)^tools: Read, Grep, Glob, Bash, WebFetch$')
        self.assertRegex(fields, r'(?m)^disallowedTools: Write, Edit, NotebookEdit, Agent$')
        for path in (ROOT / 'skills').rglob('*.md'):
            self.assertNotRegex(path.read_text(), r'harness:pr-reviewer-(?:code|logic|security|bigo|edgecase)\b',
                                str(path))

    def test_pimp_my_code_coordination_reference(self):
        skill = ROOT / 'skills/pimp-my-code/SKILL.md'
        grimoire = skill.parent / 'grimoire/coordination.md'
        self.assertTrue(grimoire.is_file())
        self.assertIn('${CLAUDE_PLUGIN_ROOT}/skills/pimp-my-code/grimoire/coordination.md', skill.read_text())

    def test_watcher_recovery_reference(self):
        shared = ROOT / 'skills/pr-watch-handler/grimoire/recovery.md'
        self.assertTrue(shared.is_file())
        for name in ('create-pr', 'pr-watch-handler'):
            caller = (ROOT / 'skills' / name / 'SKILL.md').read_text()
            self.assertIn('${CLAUDE_PLUGIN_ROOT}/skills/pr-watch-handler/grimoire/recovery.md', caller)
        self.assertIn('start-if-idle', shared.read_text())
        self.assertIn('rearm-if-idle', shared.read_text())

    def test_model_allocation(self):
        assignments = {
            'pr-reviewer': ('claude-opus-5-6', 'high'),
            'pr-reviewer-adversary': ('claude-opus-5-6', 'high'),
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
                    if event == 'PreToolUse' and match[1].endswith(('qa-browser-lifecycle.py', 'guard-branch-pr-create.sh')):
                        self.assertEqual(hook['onFailure'], 'block')
        self.assertEqual(len(actual), 11)
        self.assertEqual(len(set(actual)), len(actual))
        for event in ('SubagentStart', 'SubagentStop'):
            self.assertTrue(any(e == event and re.fullmatch(m, 'harness:qa-agent')
                                for e, m, _, _ in actual if m))

    def test_guard_command_forms_and_failures(self):
        hook = ROOT / 'hooks/guard-branch-pr-create.sh'
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, HOME=tmp, CLAUDE_PLUGIN_ROOT=tmp)
            def call(command):
                return subprocess.run(['bash', str(hook)], text=True, capture_output=True,
                                      input=json.dumps({'tool_input': {'command': command}}), env=env)
            for command in ('git switch -c feature', 'git -C ./app switch -c feature',
                            'git checkout -b feature', 'git branch feature',
                            'git worktree add -b feature /tmp/feature',
                            'gh pr create --draft', 'gh -R a/b pr create --draft',
                            'gh api repos/a/b/pulls -f title=feature',
                            'gh api --method POST repos/a/b/pulls',
                            'git status && gh pr create --draft',
                            'git status\ngh pr create --draft', 'gt submit',
                            'git status # Check working tree\ngh pr create --draft',
                            'git status\n# a comment\ngit switch -c feature',
                            'printf abc#def; git switch -c feature',
                            'printf "# literal"; gh pr create --draft',
                            r'printf \#; gh pr create --draft',
                            'git switch --create=feature', 'git checkout -bfeature',
                            'gh api -XPOST repos/a/b/pulls',
                            'gh api --method=POST repos/a/b/pulls',
                            'gh api repos/a/b/pulls --input file.json',
                            'gh api repos/a/b/pulls --raw-field=title=x',
                            'gh api repos/a/b/pulls -ftitle=x'):
                with self.subTest(command=command):
                    result = call(command)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(json.loads(result.stdout)['hookSpecificOutput']['permissionDecision'], 'deny')
            for command in ('git status', 'git branch --list', 'git switch main',
                            'gh api --method GET repos/a/b/pulls -f state=open',
                            'gh api repos/a/b/pulls', "printf 'gh pr create --draft'",
                            'gh pr view 12', "printf '%s\\n' '&&' 'gh' 'pr' 'create'",
                            'printf "%s\\n" ";" "gh" "pr" "create"',
                            "printf '%s\\n' '#' 'gh' 'pr' 'create'", 'printf abc#def',
                            '# gh pr create --draft\ngit status', r'printf \; gh pr create', 'git checkout -- -b',
                            'gh api -XGET repos/a/b/pulls -ftitle=x',
                            'gh api --method=GET repos/a/b/pulls --raw-field=state=open',
                            'gh api repos/a/b/issues -f title=x',
                            'gh api repos/a/b/pulls --method'):
                with self.subTest(command=command):
                    result = call(command)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(result.stdout, '')
            for payload in ('not json', '{}', '{"tool_input":{"command":null}}'):
                result = subprocess.run(['bash', str(hook)], text=True, input=payload,
                                        capture_output=True, env=env)
                self.assertEqual(result.returncode, 2)
                self.assertTrue(result.stderr)
            missing = subprocess.run(['/bin/bash', str(hook)], text=True,
                                     capture_output=True, env=dict(env, PATH=tmp))
            self.assertEqual(missing.returncode, 2)
            self.assertIn('requires Python', missing.stderr)

    def test_scoped_preapprovals(self):
        for name in ('playwright-cli', 'qa-planner'):
            fields = (ROOT / 'skills' / name / 'SKILL.md').read_text().split('---')[1]
            for grant in ('Bash(npm:*)', 'Bash(npx:*)', 'mcp__linear__*'):
                self.assertNotIn(grant, fields)
        project = json.loads((ROOT / 'projectSetting/settings.json').read_text())
        self.assertNotIn('mcp__chrome-devtools__*', project['permissions']['allow'])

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
