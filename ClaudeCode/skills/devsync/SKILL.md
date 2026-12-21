---
name: devsync
description: Preview or sync the current Git working tree to its configured dev box using the one-shot devsync command. Use when the user asks for a dev box sync or authorizes a sync before QA.
---

Use `~/.local/bin/devsync` in the foreground. Read the trusted local Bash config at `~/.config/devsync/<repo>.conf` first, respecting `DEVSYNC_CONF_DIR` or `XDG_CONFIG_HOME` when set. The repo name comes from the Git `origin` URL or, without an origin, the root directory name. Project-specific destinations, paths, and build mappings belong in that config. A repo without a config can only dry-run. Ask the user for its config before a real sync. Check the repo's own docs for build commands.

1. Resolve the repository root with `git rev-parse --show-toplevel` and identify the current branch and commit. The sync uses working-tree contents, including local edits and unignored new files in scope.
2. Run `~/.local/bin/devsync -n` with any requested build names or `--no-build`. Read the full output and report the counts and every proposed deletion. For a dry-run request, stop here.
3. If a deletion looks like remote-only work or data, pause for the user's decision. If the preview calls for a frontend build, consult the config's comments, `BUILD_ROOT`, `BUILD_ALIASES`, and repo instructions to build locally. Ask which build to use if those sources leave it unclear. Run a new dry run with the selected build names and review its deletion list.
4. Run `~/.local/bin/devsync` with the same arguments used for the reviewed dry run, excluding `-n`. Let it finish before starting QA. If a run times out, check that the processes started by that run have exited before retrying.
5. Report the branch and commit, files sent and deleted, builds uploaded, dependency installs, and any migrations listed by the script. A partial transfer (exit 23 or 24) is a failed sync: report the affected paths, stop affected QA, and investigate before any approved retry. The script exits before dependency installation; do not treat the preview as deployment evidence.

Keep the sync foreground and one-shot. Treat secret files as out of scope. A missing config, build, or required dependency is a blocker to report. Run migrations or additional remote commands only on explicit request.
