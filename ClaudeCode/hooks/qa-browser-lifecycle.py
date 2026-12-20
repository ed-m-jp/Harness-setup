#!/usr/bin/env python3
"""Project QA hook: own temporary output, not the shared CLI workspace.

This is a command/lifecycle guard, not a sandbox for Playwright or shell code.
"""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import uuid
from urllib.parse import urlsplit

ENGINES = {'chrome', 'firefox', 'webkit', 'msedge'}
ACTIONS = set('goto snapshot find click dblclick fill type press select check uncheck hover drag drop upload eval console requests request request-headers request-body response-headers response-body screenshot pdf video-start video-stop video-chapter video-show-actions video-hide-actions tracing-start tracing-stop go-back go-forward reload keydown keyup mousemove mousedown mouseup mousewheel dialog-accept dialog-dismiss resize tab-list tab-new tab-select tab-close generate-locator highlight run-code close'.split())
FLAGS = set('--raw --json --depth --boxes --max-results --regex --format --all --clear --static --filter --filename --submit --size --duration --description --position --path --data --style --hide --button --modifiers --timeout'.split())
EVENTS = {'SubagentStart', 'SubagentStop', 'PreToolUse', 'PostToolUse', 'PostToolUseFailure', 'PermissionDenied'}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def emit(event, text):
    print(json.dumps({'hookSpecificOutput': {'hookEventName': event, 'additionalContext': text}}))


def notice(text):
    print(json.dumps({'systemMessage': text}))


def private_dir(path):
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    require(not path.is_symlink() and path.is_dir() and path.stat().st_uid == os.getuid()
            and not path.stat().st_mode & 0o077, 'unsafe QA cache directory')


def save(path, data):
    tmp = path.with_name('state.tmp')
    require(not tmp.is_symlink(), 'unsafe state temporary file')
    tmp.write_text(json.dumps(data), encoding='utf-8')
    tmp.replace(path)


def guidance(project):
    return (project / '.claude/hook-rules/qa-browser.md').read_text(encoding='utf-8')


def words(command):
    # Accept one literal command, not shell composition or expansion. Quoted
    # selectors/expressions remain usable. No shell evaluation in this hook.
    quote = None
    escape = False
    for c in command:
        require(c not in '\r\n\x00', 'one literal command only')
        if escape:
            escape = False
        elif quote == "'":
            if c == "'":
                quote = None
        elif c == '\\':
            escape = True
        elif quote == '"':
            require(c not in '$`', 'shell expansion refused; single-quote literal data')
            if c == '"':
                quote = None
        elif c in "'\"":
            quote = c
        else:
            require(c not in ';|&<>`()$*?[]{}~#', 'shell composition/expansion refused')
    require(not quote and not escape, 'invalid quoting')
    return shlex.split(command)


def active_sessions(project):
    result = subprocess.run(['playwright-cli', 'list', '--json'], cwd=project,
                            capture_output=True, text=True, timeout=8, check=True)
    data = json.loads(result.stdout)
    require(isinstance(data, dict) and isinstance(data.get('browsers'), list),
            'unsupported session-list schema')
    browsers = data['browsers']
    require(all(isinstance(x, dict) and isinstance(x.get('name'), str)
                and x.get('status') in ('open', 'closed') for x in browsers),
            'ambiguous session-list result')
    return {x['name'] for x in browsers if x['status'] == 'open'}


def check_url(value):
    u = urlsplit(value)
    host = (u.hostname or '').lower().rstrip('.')
    require(u.scheme == 'https' and not u.username and not u.password and u.port in (None, 443)
            and (host in ('xxxxx.dev', 'xxxxx.app', 'accounts.google.com')
                 or host.endswith(('.xxxxx.dev', '.xxxxx.app'))),
            'explicit navigation outside project QA/auth hosts refused')


def evidence(project, name, value, extensions):
    require(re.fullmatch(r'\.qa-evidence/' + re.escape(name) + r'-[A-Za-z0-9_-]+\.(' + extensions + r')', value),
            'use a unique flat owned evidence path')
    folder = project / '.qa-evidence'
    require(folder.is_dir() and not folder.is_symlink(), 'unsafe evidence directory')
    dest = project / value
    require(not dest.exists() and not dest.is_symlink(), 'evidence already exists')


def validate(data, project, run, state):
    inp = data['tool_input']
    require(not inp.get('run_in_background'), 'background QA commands refused')
    args = words(inp['command'])
    require(args and args.pop(0) == 'playwright-cli', 'direct playwright-cli commands only')
    if args in (['--version'], ['--help'], ['list'], ['list', '--json'], ['--json', 'list']):
        return None
    require(not state['pending'], 'previous QA tool call has not completed')
    require(args and args[0].startswith('-s='), 'explicit owned session required')
    name = args.pop(0)[3:]
    engine = name.removeprefix(state['prefix'] + '-')
    require(engine in ENGINES and name == state['prefix'] + '-' + engine, 'foreign session refused')
    if args and args[0] in ('--raw', '--json'):
        args.pop(0)
    require(args, 'missing CLI action')
    op = args.pop(0)
    if args == ['--help'] and (op in ACTIONS or op == 'open'):
        return None
    if op == 'open':
        config = '--config=' + str(run / 'config.json')
        required = {'--headed', '--browser=' + engine, config}
        urls = [x for x in args if x not in required]
        require(len(args) == 4 and required.issubset(args) and len(urls) == 1,
                'open needs headed, assigned engine/config and one URL')
        check_url(urls[0])
        require(name not in state['sessions'], 'session name cannot be reused; start a fresh batch')
        require(not any(s != 'closed' for s in state['sessions'].values()), 'close prior engine first')
        require(name not in active_sessions(project), 'session name already active')
        state['sessions'][name] = 'uncertain'
    else:
        require(op in ACTIONS, 'unsupported or broad lifecycle action refused')
        require(state['sessions'].get(name) in ('open', 'uncertain') and
                (op == 'close' or state['sessions'][name] == 'open'), 'session not confirmed open')
        require(all(not x.startswith('-') or x.split('=', 1)[0] in FLAGS for x in args), 'unapproved CLI option')
        if op == 'close':
            require(not args, 'close takes no additional arguments')
        if op in ('goto', 'tab-new'):
            require(len(args) == 1, 'one explicit URL required')
            check_url(args[0])
        outputs = [x for x in args if x.startswith('--filename=')]
        require('--filename' not in args and len(outputs) <= 1, 'use explicit --filename=path')
        if op in ('screenshot', 'pdf'):
            require(len(outputs) == 1, 'explicit evidence filename required')
        if outputs:
            require(op in ('screenshot', 'pdf', 'snapshot', 'console', 'requests', 'request', 'request-headers', 'request-body', 'response-headers', 'response-body', 'eval'), 'file-based action refused')
            ext = {'screenshot': 'png', 'pdf': 'pdf'}.get(op, 'txt|json|yaml|yml')
            evidence(project, name, outputs[0].split('=', 1)[1], ext)
        if op == 'video-start':
            require(args and not args[0].startswith('-'), 'explicit video path required')
            evidence(project, name, args[0], 'webm')
        if op == 'video-stop':
            require(not args, 'video-stop takes no output path')
    tool_id = data.get('tool_use_id')
    require(isinstance(tool_id, str) and tool_id, 'missing tool call identity')
    state['pending'] = {'id': tool_id, 'name': name, 'op': op}
    return state


def run_directory(data, project, root):
    ids = [data.get('session_id'), data.get('agent_id')]
    require(all(isinstance(x, str) and x for x in ids), 'missing QA agent identity')
    key = hashlib.sha256(json.dumps([str(project), *ids]).encode()).hexdigest()
    return root / key


def managed(data, project, root):
    event = data['hook_event_name']
    require(Path(data['cwd']).resolve() == project, 'QA must use project root')
    run = run_directory(data, project, root)
    state_path = run / 'state.json'
    if event == 'SubagentStart' and not run.exists():
        guidance(project)
        folder = project / '.qa-evidence'
        folder.mkdir(mode=0o700, exist_ok=True)
        require(folder.is_dir() and not folder.is_symlink(), 'unsafe evidence directory')
        private_dir(run)
        (run / 'output').mkdir(mode=0o700)
        (run / 'config.json').write_text(json.dumps({'outputDir': str(run / 'output'), 'browser': {'isolated': True}}), encoding='utf-8')
        save(state_path, {'prefix': 'qa-' + uuid.uuid4().hex, 'sessions': {}, 'pending': None})
    if event == 'SubagentStop' and not run.exists():
        return  # idempotent teardown
    require(run.is_dir() and not run.is_symlink() and not state_path.is_symlink(), 'QA lifecycle not initialized')
    state = json.loads(state_path.read_text(encoding='utf-8'))
    if event == 'SubagentStart':
        emit(event, guidance(project) + '\nManaged QA: use session ' + state['prefix'] + '-<engine> and add --config=' + shlex.quote(str(run / 'config.json')) + ' to open. Use these names instead of planner suggestions. Evidence remains in .qa-evidence/.')
    elif event == 'PreToolUse':
        updated = validate(data, project, run, state)
        if updated is not None:
            save(state_path, updated)
    elif event == 'PermissionDenied':
        # Only the matching, explicitly denied call is known not to have run.
        # Other denial types may not emit this event; retain uncertain state.
        p = state['pending']
        if p and p['id'] == data.get('tool_use_id'):
            if p['op'] == 'open':
                del state['sessions'][p['name']]
            state['pending'] = None
            save(state_path, state)
    elif event in ('PostToolUse', 'PostToolUseFailure'):
        p = state['pending']
        if p and p['id'] == data.get('tool_use_id'):
            result = data.get('tool_response')
            success = (event == 'PostToolUse' and isinstance(result, dict)
                       and not result.get('interrupted') and not result.get('isError')
                       and not result.get('backgroundTaskId') and not result.get('backgrounded')
                       and result.get('exitCode', result.get('exit_code', 0)) == 0)
            if p['op'] in ('open', 'close'):
                state['sessions'][p['name']] = ('open' if p['op'] == 'open' else 'closed') if success else 'uncertain'
            state['pending'] = None
            save(state_path, state)
    elif event == 'SubagentStop':
        if state['pending'] or any(v != 'closed' for v in state['sessions'].values()):
            notice('QA cleanup deferred: unresolved command/session; retained ' + str(run))
        elif state['sessions'] and set(state['sessions']) & active_sessions(project):
            notice('QA cleanup deferred: owned name still active; retained ' + str(run))
        else:
            require(shutil.rmtree.avoids_symlink_attacks, 'safe directory deletion unavailable')
            shutil.rmtree(run)


def main(data):
    require(isinstance(data, dict), 'invalid hook payload')
    event = data.get('hook_event_name')
    require(event in EVENTS, 'unknown lifecycle event')
    project = Path(os.environ['CLAUDE_PROJECT_DIR']).resolve(strict=True)
    if data.get('agent_type') != 'qa-agent':
        if event == 'PreToolUse':
            require(not data.get('agent_id') or data.get('agent_type'), 'missing agent type; cannot classify browser call')
            emit(event, guidance(project))
        return
    root = Path.home() / '.cache/harness-browser-qa'
    private_dir(root)
    lock = root / '.lock'
    fd = os.open(lock, os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
    with os.fdopen(fd, 'w') as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        managed(data, project, root)


def run():
    os.umask(0o077)
    data = None
    try:
        data = json.load(sys.stdin)
        main(data)
        return 0
    except Exception as exc:
        event = data.get('hook_event_name') if isinstance(data, dict) else None
        # Invalid/unclassified input is fail-closed. Known lifecycle events
        # must not force an agent to keep working on a housekeeping failure.
        reason = type(exc).__name__
        if isinstance(exc, (ValueError, KeyError, OSError, subprocess.SubprocessError)):
            reason += ': ' + str(exc)
        if event in EVENTS - {'PreToolUse'}:
            try:
                project = Path(os.environ['CLAUDE_PROJECT_DIR']).resolve(strict=True)
                location = str(run_directory(data, project, Path.home() / '.cache/harness-browser-qa'))
            except Exception:
                location = 'unresolved QA cache path'
            prefix = 'QA cleanup deferred' if event == 'SubagentStop' else 'QA lifecycle incomplete (' + event + ')'
            notice(prefix + ': ' + reason + '; retained state if present at ' + location)
            return 0
        print('QA lifecycle refused: ' + reason, file=sys.stderr)
        return 2


if __name__ == '__main__':
    sys.exit(run())
