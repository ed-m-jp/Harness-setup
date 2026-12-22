#!/usr/bin/env python3
"""Read-only inventory of a legacy standalone harness installation against Git revisions."""
import argparse
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys

PREVIOUS = ('88d2b08129bafc3e6bdc46c183d9f07c604cba1f',
            'c5b70064465968453ac5afabe072803cc495ca97',
            'ccf4ef11dd12da6793b40abcf048ca6e03dd7123')
RETIRED = ('skills/grill-me', 'skills/grilling', 'skills/pr-review-panel', 'skills/review-handoff',
           'skills/context-audit/grimoire/session-history.md', 'hooks/pr-default-reviewers.sh',
           'skills/light-task-runner')
LIMIT = 4 * 1024 * 1024
OK = {'match', 'optional_missing', 'configured', 'not_configured'}


def git(repo, *args):
    return subprocess.run(['git', '--no-replace-objects', '-C', str(repo), *args],
                          check=True, capture_output=True, timeout=30,
                          env=dict(os.environ, GIT_OPTIONAL_LOCKS='0', GIT_NO_LAZY_FETCH='1',
                                   GIT_TERMINAL_PROMPT='0')).stdout


def inventory(repo, revision):
    sha = git(repo, 'rev-parse', '--verify', '--end-of-options', revision + '^{commit}').decode().strip()
    files = {}
    for row in git(repo, 'ls-tree', '-r', '-z', '--full-tree', sha, '--', 'ClaudeCode/').split(b'\0'):
        if not row:
            continue
        meta, path = row.decode('utf-8').split('\t', 1)
        mode, kind, blob = meta.split()
        rel = path.removeprefix('ClaudeCode/')
        if path == rel or any(part in ('', '.', '..') for part in rel.split('/')):
            raise ValueError('invalid source path')
        if managed(rel) or rel == 'settings.json':
            if kind != 'blob' or mode not in ('100644', '100755'):
                raise ValueError('unsupported managed source entry')
            files[rel] = blob
    if not {'CLAUDE.md', 'MEMORY.md', 'settings.json'} <= files.keys():
        raise ValueError('not a complete standalone harness source revision; use a pre-plugin revision')
    return sha, files


def managed(rel):
    return (rel in ('CLAUDE.md', 'MEMORY.md', 'bin/devsync')
            or rel.startswith(('agents/', 'memory/'))
            or rel.startswith('skills/') and rel.count('/') >= 2
            or rel.startswith('hooks/') and rel.endswith(('.sh', '.py')))


def inspect_path(root, rel):
    """Reject symlinks and non-directories inside the explicitly selected root."""
    path = root
    if not stat.S_ISDIR(path.lstat().st_mode):
        raise ValueError('unsafe root')
    parts = rel.split('/')
    for i, part in enumerate(parts):
        path = path / part
        mode = path.lstat().st_mode
        if stat.S_ISLNK(mode) or (i < len(parts) - 1 and not stat.S_ISDIR(mode)):
            raise ValueError('unsafe installed path')
    return path, mode


def local_bytes(root, rel):
    path, mode = inspect_path(root, rel)
    if not stat.S_ISREG(mode) or path.stat().st_size > LIMIT:
        raise ValueError('unsafe or oversized installed file')
    with path.open('rb') as stream:
        data = stream.read(LIMIT + 1)
    if len(data) > LIMIT:
        raise ValueError('oversized installed file')
    return data


def blob_hash(data, expected):
    return hashlib.new('sha1' if len(expected) == 40 else 'sha256',
                       b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()


def optional(rel, require_browser, require_devsync):
    return (rel.endswith(('-test.py', '-test.sh'))
            or rel == 'memory/reference_google_profile_playwright.md'
            or rel == 'hooks/qa-browser-lifecycle.py' and not require_browser
            or rel == 'bin/devsync' and not require_devsync)


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError('duplicate JSON key')
        result[key] = value
    return result


def settings(data):
    result = json.loads(data, object_pairs_hook=unique_object)
    if not isinstance(result, dict):
        raise ValueError('invalid settings object')
    return result


def registrations(data):
    hooks = data.get('hooks', {})
    if not isinstance(hooks, dict):
        raise ValueError('invalid hook registrations')
    result = []
    for event, groups in hooks.items():
        if not isinstance(groups, list):
            raise ValueError('invalid hook groups')
        for group in groups:
            if not isinstance(group, dict) or not isinstance(group.get('hooks'), list):
                raise ValueError('invalid hook group')
            match = {k: v for k, v in group.items() if k != 'hooks'}
            match.setdefault('matcher', '')
            for hook in group['hooks']:
                if not isinstance(hook, dict):
                    raise ValueError('invalid hook entry')
                result.append((event, match, hook))
    return result


def mentions(entry, script):
    cmd = entry[2].get('command')
    return isinstance(cmd, str) and script in cmd


def reviewer_status(env):
    if not isinstance(env, dict):
        return 'invalid'
    owner = env.get('PR_DEFAULT_REVIEWERS_OWNER', '')
    raw = env.get('PR_DEFAULT_REVIEWERS', '')
    if not isinstance(owner, str) or not isinstance(raw, str):
        return 'invalid'
    if bool(owner) != bool(raw):
        return 'incomplete'
    if not owner:
        return 'not_configured'
    names = [name.strip() for name in raw.split(',')]
    login = re.compile(r'[A-Za-z0-9][A-Za-z0-9-]{0,38}')
    return ('configured' if login.fullmatch(owner) and all(login.fullmatch(x) for x in names)
            and len({x.lower() for x in names}) == len(names) else 'invalid')


def check_settings(reference, installed, env, add, retired_hooks):
    expected = registrations(reference)
    actual = registrations(installed)
    for script in ('guard-branch-pr-create.sh', 'pr-watch.sh', 'pr-watch-session-end.sh'):
        wanted = [entry for entry in expected if mentions(entry, script)]
        found = [entry for entry in actual if mentions(entry, script)]
        status = 'match' if len(wanted) == len(found) and all(found.count(x) == wanted.count(x) for x in wanted) else 'different'
        add('settings:hook:' + script, status)
    for script in sorted(retired_hooks):
        if any(mentions(entry, script) for entry in actual):
            add('settings:retired-hook:' + script, 'retired_present')
    for key in ('model', 'effortLevel', 'modelSettings'):
        add('settings:' + key, 'match' if installed.get(key) == reference.get(key) else 'different')
    rp, ip = reference.get('permissions', {}), installed.get('permissions', {})
    if not isinstance(ip, dict) or not isinstance(rp, dict):
        raise ValueError('invalid permissions object')
    add('settings:permissions.defaultMode', 'match' if ip.get('defaultMode') == rp.get('defaultMode') else 'different')
    denies = ip.get('deny', [])
    if not isinstance(denies, list) or not all(isinstance(x, str) for x in denies):
        raise ValueError('invalid deny list')
    add('settings:permissions.deny', 'match' if set(rp.get('deny', [])) <= set(denies) else 'different')
    add('reviewer-defaults:settings.env', reviewer_status(installed.get('env', {})))
    add('reviewer-defaults:process-env', reviewer_status(env))


def audit(repo, revision, previous, config, bin_dir, require_browser=False, require_devsync=False, env=None):
    sha, current = inventory(repo, revision)
    historical, unavailable = [], 0
    for rev in previous:
        try:
            old_sha, files = inventory(repo, rev)
        except subprocess.CalledProcessError:
            unavailable += 1
            continue
        if old_sha != sha:
            historical.append((old_sha, files))
    findings = []

    def add(item, status):
        findings.append({'item': item, 'status': status})

    for rel, expected in sorted(current.items()):
        if rel == 'settings.json':
            continue
        root, name = (bin_dir, 'devsync') if rel == 'bin/devsync' else (config, rel)
        try:
            data = local_bytes(root, name)
            actual = blob_hash(data, expected)
            if actual == expected:
                status = 'match'
            elif any(files.get(rel) == actual for _, files in historical):
                status = 'matches_previous'
            else:
                status = 'different'
            if rel == 'bin/devsync' and not os.access(root / name, os.X_OK):
                add('bin/devsync:executable', 'different')
        except FileNotFoundError:
            status = 'optional_missing' if optional(rel, require_browser, require_devsync) else 'missing'
        except (OSError, ValueError):
            status = 'unsafe'
        add(rel, status)
    retired = set(RETIRED)
    retired.update(rel for _, files in historical for rel in files.keys() - current.keys() if managed(rel))
    for rel in sorted(retired):
        if rel in current or any(x.startswith(rel + '/') for x in current):
            continue
        if any(rel.startswith(parent + '/') for parent in RETIRED):
            continue
        try:
            root, name = (bin_dir, 'devsync') if rel == 'bin/devsync' else (config, rel)
            inspect_path(root, name)
            add(rel, 'retired_present')
        except FileNotFoundError:
            pass
        except (OSError, ValueError):
            add(rel, 'unsafe')
    reference = settings(git(repo, 'cat-file', 'blob', current['settings.json']))
    try:
        installed = settings(local_bytes(config, 'settings.json'))
        pending = []
        check_settings(reference, installed, dict(os.environ) if env is None else env,
                       lambda item, status: pending.append({'item': item, 'status': status}),
                       {Path(x).name for x in retired if x.startswith('hooks/') and x not in current})
        findings.extend(pending)
    except FileNotFoundError:
        add('settings.json', 'missing')
    except (OSError, ValueError, RecursionError):
        add('settings.json', 'unsafe')
    return {'reference_sha': sha, 'comparison_shas': sorted({x for x, _ in historical}),
            'unavailable_comparisons': unavailable,
            'counts': dict(sorted(Counter(x['status'] for x in findings).items())),
            'findings': findings}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--revision', default='HEAD', help='reviewed source Git revision')
    parser.add_argument('--previous', action='append', help='known prior revision (repeatable; defaults to A/B/C checkpoints)')
    parser.add_argument('--config-dir', type=Path, default=Path(os.environ.get('CLAUDE_CONFIG_DIR') or Path.home() / '.claude'))
    parser.add_argument('--bin-dir', type=Path, default=Path.home() / '.local/bin')
    parser.add_argument('--require-managed-browser', action='store_true')
    parser.add_argument('--require-devsync', action='store_true')
    args = parser.parse_args(argv)
    try:
        result = audit(Path(__file__).resolve().parents[2], args.revision, args.previous or PREVIOUS,
                       args.config_dir.expanduser(), args.bin_dir.expanduser(), args.require_managed_browser, args.require_devsync)
    except (OSError, ValueError, subprocess.SubprocessError, RecursionError):
        print('Installation check could not read the selected source revision safely.', file=sys.stderr)
        return 2
    print(json.dumps(result, indent=2))
    return int(bool(result['unavailable_comparisons']) or any(x['status'] not in OK for x in result['findings']))


if __name__ == '__main__':
    sys.exit(main())
