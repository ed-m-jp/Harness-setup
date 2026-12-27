#!/usr/bin/env bash
# Workflow reminder, not an authorization or shell security boundary.
if ! command -v python3 >/dev/null 2>&1; then
  printf '%s\n' 'Branch/PR workflow guard requires Python 3.9+ on PATH; repair the installation before using Bash.' >&2
  exit 2
fi
exec python3 "${BASH_SOURCE[0]%/*}/guard-branch-pr-create.py"
