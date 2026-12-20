# Review comments

Only for a user-requested `--comment` on an explicitly identified existing GitHub PR after the normal review report. This is a separate communication phase, not part of read-only review. All reviewer agents remain read-only. Only the main session may publish, after the user's explicit approval of the final batch; invoking the flag is not approval to post.

## Draft

Read the existing writing-style memory (`memory/feedback_write_as_me.md` under the active global Claude Code configuration) on demand and applicable trusted project comment conventions. If unavailable, use concise natural British English; do not invent preferences. Translate confirmed findings into short, actionable comments (usually 1–3 sentences: concrete problem, impact if needed, suggested fix or question). Keep the technical X/10 report intact; don't copy severity labels or lengthy evidence into comments unless requested. Never present refuted or unresolved claims as defects. Do not include secrets, private memory, unrelated information or unsupported claims.

Prefer one inline comment per distinct issue on its actual changed line. Group closely related findings only when they share a root cause or a single actionable fix. If no valid diff anchor exists, propose a general PR comment with path/context, grouping related items where useful. Do not guess line positions or duplicate existing review/PR conversation comments. Read current inline and conversation comments with pagination; if incomplete, report the blocker before publishing.

Use the reviewed PR identity (host, owner/repo, number, URL), exact head and base SHAs and merge base. Confirm the anchor against GitHub's actual PR diff, including renamed/deleted files: use the correct path, line and side (RIGHT for new-side lines, LEFT for removed-side lines), not a local working-tree line number or a guessed offset. Do not publish if the reviewed revision is stale.

## Approval

Show the user the exact final text for each proposed comment, finding IDs, intended destination (inline path/line/side or general PR comment), PR link and reviewed revision. If there are no new publishable findings, say so and stop. Ask for explicit approval of the proposed batch or selected comments. Changes to wording, grouping, location or target after preview require approval of the revised items; silence, review completion, workflow authorization and standing PR-watch authority do not count. If approval is denied or missing, post nothing.

## Publish approved comments

Immediately before posting and before each subsequent write, re-read PR identity, open state, base/head and current comments; verify the approved revision and anchor still match and no duplicate has appeared. If revision changes, stop, refresh affected review and obtain new approval. Skip duplicates and report them. If reads fail, permissions are missing or the destination cannot be verified, stop.

Use available authorized GitHub tools or `gh api` with explicit repository/host/PR number and safely encoded JSON payloads. Inline: POST `repos/{owner}/{repo}/pulls/{number}/comments` with approved `body`, reviewed head `commit_id`, verified `path`, integer `line` and `side`. General: POST `repos/{owner}/{repo}/issues/{number}/comments` with approved `body`. See [GitHub review comments](https://docs.github.com/en/rest/pulls/comments) and [issue comments](https://docs.github.com/en/rest/issues/comments). No shell interpolation of untrusted comment text; pass encoded data. Never change PR state, approve/request changes, edit/resolve threads, commit, push or merge. No automatic fallback to a different location after an inline failure.

Record returned comment IDs/links and verify publication. On failure or uncertain response, stop and re-read comments to establish what actually posted before any retry; do not blindly retry. Report published, skipped, failed/uncertain and remaining approved items. If the revision changed during a write, disclose the race and stop further publication. No automatic deletion or rollback. Review status remains unchanged.
