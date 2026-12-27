#!/usr/bin/env python3
"""Read-only inventory of a selected native harness plugin and local configuration."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

from check_installation import blob_hash, git, local_bytes, mentions, registrations, settings


PLUGIN = 'harness@edward-harness'
HOOKS = ('guard-branch-pr-create.sh', 'pr-watch.sh', 'pr-watch-session-end.sh',
         'qa-browser-lifecycle.py')
REQUIRED = ('claude', 'git', 'bash', 'python3', 'jq', 'flock', 'timeout', 'gh')


def runtime_file(rel):
    return (rel == '.claude-plugin/plugin.json'
            or rel.startswith(('skills/', 'agents/', 'hooks/', 'bin/'))
            and not Path(rel).name.startswith(('.', 'test_'))
            and not rel.endswith(('-test.py', '-test.sh')))


def inventory(source, revision):
    sha = git(source, 'rev-parse', '--verify', '--end-of-options',
              revision + '^{commit}').decode().strip()
    files = {}
    for row in git(source, 'ls-tree', '-r', '-z', '--full-tree', sha,
                   '--', 'ClaudeCode/').split(b'\0'):
        if not row:
            continue
        meta, path = row.decode().split('\t', 1)
        mode, kind, blob = meta.split()
        rel = path.removeprefix('ClaudeCode/')
        if path == rel or any(part in ('', '.', '..') for part in rel.split('/')):
            raise ValueError('invalid source path')
        if runtime_file(rel) or rel in ('CLAUDE.md', 'MEMORY.md') or rel.startswith('memory/'):
            if kind != 'blob' or mode not in ('100644', '100755'):
                raise ValueError('unsupported source entry')
            files[rel] = blob
    if not {'.claude-plugin/plugin.json', 'hooks/hooks.json', 'CLAUDE.md',
            'MEMORY.md'} <= files.keys():
        raise ValueError('not a complete native plugin revision')
    return sha, files


def compare_file(root, rel, blob):
    try:
        return 'match' if blob_hash(local_bytes(root, rel), blob) == blob else 'different'
    except FileNotFoundError:
        return 'missing'
    except (OSError, ValueError):
        return 'unreadable'


def setting_value(data, key):
    if key not in data:
        return 'unset'
    if data[key] is False:
        return 'false'
    if data[key] is True:
        return 'true'
    return 'configured_other'


def configuration_layer(root, rel):
    try:
        data = settings(local_bytes(root, rel))
        enabled = data.get('enabledPlugins', {})
        if not isinstance(enabled, dict):
            raise ValueError('invalid plugin setting')
        counts = {script: sum(mentions(entry, script) for entry in registrations(data))
                  for script in HOOKS}
        return {'status': 'read', 'harness_enabled': setting_value(enabled, PLUGIN),
                'attribution': setting_value(data, 'attribution'),
                'possible_legacy_hook_registrations': counts}
    except FileNotFoundError:
        return {'status': 'missing'}
    except (OSError, ValueError, TypeError):
        return {'status': 'unreadable'}


def presence(path):
    try:
        path.stat()
        return 'present'
    except FileNotFoundError:
        return 'missing'
    except OSError:
        return 'unknown'


def audit(source, revision, plugin_root, config, project):
    sha, files = inventory(source, revision)
    runtime = {rel: compare_file(plugin_root, rel, blob)
               for rel, blob in sorted(files.items()) if runtime_file(rel)}
    extras = sorted(str(path.relative_to(plugin_root))
                    for pattern in ('skills/*/SKILL.md', 'agents/*.md')
                    for path in plugin_root.glob(pattern)
                    if str(path.relative_to(plugin_root)) not in runtime)
    policy = {rel: compare_file(config, rel, files[rel])
              for rel in ('CLAUDE.md', 'MEMORY.md')}
    try:
        policy['memory_import_declared'] = bool(re.search(
            rb'(?m)^\s*@MEMORY\.md\s*$', local_bytes(config, 'CLAUDE.md')))
    except (OSError, ValueError):
        policy['memory_import_declared'] = 'unknown'
    policy['reviewed_memory_notes'] = {
        rel: compare_file(config, rel, blob)
        for rel, blob in sorted(files.items()) if rel.startswith('memory/')}
    layers = {'user': configuration_layer(config, 'settings.json')}
    if project is not None:
        for name, rel in (('project', '.claude/settings.json'),
                          ('project_local', '.claude/settings.local.json')):
            layers[name] = configuration_layer(project, rel)
    else:
        layers.update(project={'status': 'unknown'}, project_local={'status': 'unknown'})
    binaries = {name: bool(shutil.which(name)) for name in REQUIRED}
    potential_duplicates = any(any(layer.get('possible_legacy_hook_registrations', {}).values())
                               for layer in layers.values())
    devsync_dir = Path(os.environ.get('DEVSYNC_CONF_DIR',
                         str(Path(os.environ.get('XDG_CONFIG_HOME', str(Path.home() / '.config')))
                             / 'devsync')))
    optional = {
        'browser_cli_present': bool(shutil.which('playwright-cli')),
        'browser_policy_presence': presence(project / '.claude/qa-browser.local.json')
        if project is not None else 'unknown',
        'rsync_present': bool(shutil.which('rsync')),
        'ssh_present': bool(shutil.which('ssh')),
        'devsync_config_presence': presence(devsync_dir),
        'actual_qa_and_devsync_readiness': 'unknown',
    }
    review_required = (any(value != 'match' for value in runtime.values()) or bool(extras)
                       or any(policy[key] != 'match' for key in ('CLAUDE.md', 'MEMORY.md'))
                       or policy['memory_import_declared'] is not True
                       or any(value != 'match' for value in policy['reviewed_memory_notes'].values())
                       or any(layer['status'] == 'unreadable' for layer in layers.values())
                       or any(layer.get('harness_enabled') == 'false'
                              or layer.get('attribution') in ('true', 'configured_other')
                              for layer in layers.values())
                       or not any(layer.get('harness_enabled') == 'true' for layer in layers.values())
                       or not any(layer.get('attribution') == 'false' for layer in layers.values())
                       or potential_duplicates or not all(binaries.values()))
    return {
        'reviewed_revision': sha,
        'selected_runtime_files': runtime,
        'unexpected_skill_or_agent_entries': extras,
        'local_policy': policy,
        'configuration_layers': layers,
        'possible_duplicate_registrations': potential_duplicates,
        'required_binaries_present': binaries,
        'optional_prerequisites': optional,
        'runtime_state': {
            'loaded_plugin_revision': 'unknown',
            'loaded_skill_agent_identifiers': 'unknown',
            'effective_enabled_plugins': 'unknown',
            'effective_attribution': 'unknown',
            'effective_hook_registrations': 'unknown',
            'loaded_policy_and_memory': 'unknown',
            'managed_and_session_overrides': 'unknown',
        },
        'review_required': review_required,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument('--revision', required=True)
    parser.add_argument('--plugin-root', type=Path, required=True)
    parser.add_argument('--config-dir', type=Path,
                        default=Path(os.environ.get('CLAUDE_CONFIG_DIR', str(Path.home() / '.claude'))))
    parser.add_argument('--project', type=Path)
    args = parser.parse_args()
    try:
        result = audit(args.source, args.revision, args.plugin_root, args.config_dir, args.project)
    except (OSError, ValueError, subprocess.SubprocessError):
        print('Unable to inspect the specified reviewed checkout or installation.', file=sys.stderr)
        return 2
    print(json.dumps(result, indent=2, sort_keys=True))
    return int(result['review_required'])


if __name__ == '__main__':
    sys.exit(main())
