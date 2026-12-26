"""Recognise common literal delivery commands; a skill marker is not approval."""
import json
import os
from pathlib import Path
import re
import shlex
import sys


GIT_VALUE_OPTIONS = {'-C', '-c', '--git-dir', '--work-tree', '--namespace',
                     '--config-env', '--super-prefix'}
GH_VALUE_OPTIONS = {'-R', '--repo', '--hostname'}


SHELL_TOKEN = re.compile(
    r"(?P<space>[ \t\r]+)|(?P<comment>\#[^\n]*)|(?P<separator>[;&|()\n]+)"
    r"|(?P<word>(?:'[^']*'|\"(?:\\[\s\S]|[^\"\\])*\"|\\[\s\S]|[^ \t\r\n;&|()'\"\\])+)")


def commands(source):
    current = []
    offset = 0
    while offset < len(source):
        token = SHELL_TOKEN.match(source, offset)
        if token is None:
            raise ValueError('unsupported shell syntax')
        offset = token.end()
        if token.lastgroup == 'word':
            current.extend(shlex.split(token.group(), comments=False))
        elif token.lastgroup == 'separator' and current:
            yield current
            current = []
    if current:
        yield current


def strip_global_options(args, value_options):
    index = 0
    while index < len(args) and args[index].startswith('-'):
        option = args[index]
        index += 2 if option in value_options else 1
    return args[index:]


def has_option(args, options):
    for token in args:
        if token == '--':
            break
        if token.split('=', 1)[0] in options:
            return True
        if any(len(flag) == 2 and token.startswith(flag) and len(token) > 2
               for flag in options):
            return True
    return False


def gh_creates_pr(args):
    method = None
    fields = False
    endpoint = None
    index = 0
    while index < len(args):
        token = args[index]
        index += 1
        key, eq, value = token.partition('=')
        if key in {'-X', '--method'}:
            if not eq:
                value = args[index]
                index += 1
            method = value.upper()
        elif token.startswith('-X') and len(token) > 2:
            method = token[2:].upper()
        elif key in {'-f', '-F', '--field', '--raw-field', '--input'}:
            fields = True
            if not eq:
                index += 1
        elif token.startswith(('-f', '-F')) and len(token) > 2:
            fields = True
        elif key in {'-H', '--header', '--hostname', '--cache', '-q', '--jq',
                     '-t', '--template', '-p', '--preview'}:
            if not eq:
                index += 1
        elif not token.startswith('-') and endpoint is None:
            endpoint = token
    return bool(endpoint and re.search(r'(?:^|/)repos/[^/]+/[^/]+/pulls/?(?:\?.*)?$', endpoint)
                and (method == 'POST' or (method is None and fields)))


def delivery_command(tokens):
    while tokens and (re.match(r'^[A-Za-z_][A-Za-z_0-9]*=', tokens[0])
                      or tokens[0] in {'command', 'exec', '!'}):
        tokens = tokens[1:]
    if not tokens:
        return None
    program, *args = tokens
    program = Path(program).name
    if program == 'git':
        args = strip_global_options(args, GIT_VALUE_OPTIONS)
        if not args:
            return None
        action, *rest = args
        if action in {'switch', 'checkout'} and has_option(
                rest, {'-b', '-B', '-c', '-C', '--create', '--force-create'}):
            return 'branch creation'
        if action == 'worktree' and rest[:1] == ['add'] and has_option(rest[1:], {'-b', '-B'}):
            return 'branch creation'
        if action == 'branch':
            # Only ordinary creation; list, delete, rename and other operations
            # remain subject to existing Git policy and tool permissions.
            if rest and not rest[0].startswith('-'):
                return 'branch creation'
    elif program == 'gh':
        args = strip_global_options(args, GH_VALUE_OPTIONS)
        if args[:2] == ['pr', 'create']:
            return 'gh pr create'
        if args[:1] == ['api'] and gh_creates_pr(args[1:]):
            return 'PR creation through gh api'
    elif program == 'gt' and args[:1] and args[0] in {'create', 'c', 'submit', 's', 'ss'}:
        return 'Graphite create/submit'
    return None


def skill_seen(transcript, root):
    if not transcript:
        return False
    marker = 'Base directory for this skill: ' + str(root / 'skills/create-pr')
    try:
        with Path(transcript).open(encoding='utf-8') as stream:
            for line in stream:
                if not line.strip():
                    continue
                entry = json.loads(line)
                if entry.get('type') != 'user':
                    continue
                content = entry.get('message', {}).get('content', [])
                if isinstance(content, str):
                    content = [{'type': 'text', 'text': content}]
                for block in content:
                    if isinstance(block, dict) and block.get('type') == 'text':
                        value = block.get('text', '')
                        if isinstance(value, str) and (value == marker or value.startswith(marker + '\n')):
                            return True
    except (OSError, ValueError, TypeError, AttributeError):
        return False
    return False


def main():
    try:
        payload = json.load(sys.stdin)
        command = payload['tool_input']['command']
        if not isinstance(command, str) or not command.strip():
            raise ValueError('missing Bash command')
    except (ValueError, TypeError, KeyError):
        print('Branch/PR workflow guard could not read the Bash command; repair the hook or use a simple literal command.', file=sys.stderr)
        return 2
    # This recogniser deliberately does not parse arbitrary Bash programs.
    # A here-document or shell-specific quoting may not be understood by shlex.
    # Unsupported syntax is outside the workflow reminder's scope; ordinary
    # permissions and delivery policy still apply.
    try:
        blocked = next((reason for tokens in commands(command)
                        if (reason := delivery_command(tokens))), None)
    except (ValueError, IndexError):
        return 0
    if blocked is None:
        return 0
    plugin = os.environ.get('CLAUDE_PLUGIN_ROOT')
    root = Path(plugin) if plugin else Path.home() / '.claude'
    if skill_seen(payload.get('transcript_path'), root):
        return 0
    skill = 'harness:create-pr' if plugin else 'create-pr'
    reason = (f'Blocked: {blocked} requires /{skill}. Load it only for an authorized task; '
              'a skill load does not grant approval.')
    print(json.dumps({'hookSpecificOutput': {'hookEventName': 'PreToolUse',
                      'permissionDecision': 'deny', 'permissionDecisionReason': reason}}))
    return 0


if __name__ == '__main__':
    sys.exit(main())
