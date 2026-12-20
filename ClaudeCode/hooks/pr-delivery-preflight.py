#!/usr/bin/env python3
"""Read-only draft delivery checks. Scope/QA/authorization remain caller decisions."""
import argparse
import json
import os
import re
import subprocess
import sys
from urllib.parse import quote

REPO = re.compile(r"[A-Za-z0-9-]+/[A-Za-z0-9_.-]+")
LOGIN = re.compile(r"[A-Za-z0-9][A-Za-z0-9-]{0,38}")
SHA = re.compile(r"[a-f0-9]{40}")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def repository(value):
    require(isinstance(value, str) and REPO.fullmatch(value)
            and value.split('/')[1] not in ('.', '..'), 'invalid github.com repository')


def refname(value):
    require(isinstance(value, str) and value and not value.startswith('-')
            and not any(c.isspace() or ord(c) < 32 for c in value)
            and ':' not in value, 'invalid branch ref')


def lookup(base_repo, head_repo, head_ref, base_ref):
    repository(base_repo)
    repository(head_repo)
    refname(head_ref)
    refname(base_ref)
    result = subprocess.run(
        ['gh', 'api', '--hostname', 'github.com', '--method', 'GET',
         '--paginate', '--slurp', 'repos/' + base_repo + '/pulls',
         '-f', 'state=open', '-f', 'head=' + head_repo.split('/')[0] + ':' + head_ref,
         '-f', 'per_page=100'],
        capture_output=True, text=True, check=True, timeout=60)
    pages = json.loads(result.stdout)
    require(isinstance(pages, list) and pages and all(isinstance(p, list) for p in pages),
            'invalid or incomplete PR lookup result')
    prs = [p for page in pages for p in page]
    require(len(prs) <= 1, 'multiple matching open PRs')
    snapshot = dict(base_repo=base_repo, head_repo=head_repo, head_ref=head_ref,
                    base_ref=base_ref, number=None, head_sha=None, url=None)
    if not prs:
        return snapshot
    pr = prs[0]
    require(pr['state'] == 'open' and pr['draft'] is True, 'existing PR is not an open draft')
    require(pr['head']['repo']['full_name'].lower() == head_repo.lower()
            and pr['head']['ref'] == head_ref
            and pr['base']['repo']['full_name'].lower() == base_repo.lower()
            and pr['base']['ref'] == base_ref, 'existing PR target differs')
    number, sha = pr['number'], pr['head']['sha']
    require(type(number) is int and number > 0 and isinstance(sha, str)
            and SHA.fullmatch(sha), 'invalid PR identity')
    url = 'https://github.com/' + base_repo + '/pull/' + str(number)
    require(isinstance(pr['html_url'], str) and pr['html_url'].lower() == url.lower(),
            'unexpected PR URL')
    snapshot.update(number=number, head_sha=sha, url=url)
    return snapshot


def check_remote_sha(head_repo, head_ref, expected):
    repository(head_repo)
    refname(head_ref)
    require(isinstance(expected, str) and SHA.fullmatch(expected),
            'invalid expected remote SHA')
    # Read the exact branch ref from the same host/repo as the push.
    # Encoding the branch preserves slash-containing branch names.
    result = subprocess.run(
        ['gh', 'api', '--hostname', 'github.com', '--method', 'GET',
         'repos/' + head_repo + '/git/ref/heads/' + quote(head_ref, safe='')],
        capture_output=True, text=True, check=True, timeout=60)
    data = json.loads(result.stdout)
    require(isinstance(data, dict) and data.get('ref') == 'refs/heads/' + head_ref,
            'unexpected remote ref')
    obj = data.get('object')
    require(isinstance(obj, dict) and obj.get('type') == 'commit'
            and isinstance(obj.get('sha'), str) and SHA.fullmatch(obj['sha']),
            'invalid remote commit identity')
    require(obj['sha'] == expected, 'remote branch SHA differs from validated commit')
    return obj['sha']


def check_expected(snapshot, number, sha):
    if number is None and sha is None:
        return
    require(number is not None and sha is not None, 'expected number and SHA must be supplied together')
    if number == 'none':
        require(sha == 'none' and snapshot['number'] is None, 'PR appeared or expectation invalid')
    else:
        require(number.isascii() and number.isdecimal() and int(number) > 0
                and SHA.fullmatch(sha), 'invalid expected PR identity')
        require(snapshot['number'] == int(number) and snapshot['head_sha'] == sha,
                'PR number or remote head changed')


def reviewers(base_repo, explicit=None, env=None):
    repository(base_repo)
    env = os.environ if env is None else env
    if explicit is not None:
        raw = explicit
        source = 'explicit'
    else:
        owner = env.get('PR_DEFAULT_REVIEWERS_OWNER', '')
        raw = env.get('PR_DEFAULT_REVIEWERS', '')
        require(bool(owner) == bool(raw), 'incomplete default reviewer configuration')
        require(not owner or LOGIN.fullmatch(owner), 'invalid configured reviewer owner')
        if not owner or owner.lower() != base_repo.split('/')[0].lower():
            return dict(source='none', reviewers=[])
        source = 'configured'
    names = [name.strip() for name in raw.split(',')] if raw else []
    require(all(LOGIN.fullmatch(name) for name in names), 'invalid reviewer login')
    require(len({name.lower() for name in names}) == len(names), 'duplicate reviewer login')
    return dict(source=source, reviewers=names)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command', required=True)
    query = commands.add_parser('lookup')
    for name in ('base_repo', 'head_repo', 'head_ref', 'base_ref'):
        query.add_argument(name)
    query.add_argument('--expect-number')
    query.add_argument('--expect-sha')
    query.add_argument('--expect-remote-sha')
    selection = commands.add_parser('reviewers')
    selection.add_argument('base_repo')
    selection.add_argument('--explicit')
    args = parser.parse_args(argv)
    try:
        if args.command == 'lookup':
            output = lookup(args.base_repo, args.head_repo, args.head_ref, args.base_ref)
            check_expected(output, args.expect_number, args.expect_sha)
            if args.expect_remote_sha is not None:
                output['remote_sha'] = check_remote_sha(args.head_repo, args.head_ref, args.expect_remote_sha)
        else:
            output = reviewers(args.base_repo, args.explicit)
        print(json.dumps(output))
        return 0
    except (ValueError, KeyError, TypeError, AttributeError, OSError, subprocess.SubprocessError) as exc:
        # No successful empty lookup on errors, and no raw credential/API output.
        reason = str(exc) if type(exc) is ValueError else type(exc).__name__
        print('PR delivery blocked: ' + reason, file=sys.stderr)
        return 2


if __name__ == '__main__':
    sys.exit(main())
