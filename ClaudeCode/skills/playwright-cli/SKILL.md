---
name: playwright-cli
description: Automate browser interactions, test web pages and work with Playwright tests.
allowed-tools: Bash(playwright-cli:*) Bash(npx:*) Bash(npm:*)
---

# Browser automation with playwright-cli

Local fork of the bundled @playwright/cli skill. Keep the installed CLI version and supported options in view; upstream reference: https://github.com/microsoft/playwright-cli. Reconcile manually after an approved upgrade.

## Start and reuse

Check `playwright-cli --version` and `--help` once; use installed command help where available before optional features. Do not assume upstream main matches the installed release. If unsupported, use a compatible command or report the limitation. No automatic installation/upgrades in QA. If explicitly installing, check existing local CLI first (version-specific invocation, e.g. `npx --no-install playwright-cli --version` or `npx playwright cli` if the installed package supports it); use the approved version and install needed engines separately.

Use a unique named session for each isolated task/batch, not a shared default. Explicitly pass `-s=<name>` on every browser command; check ownership before opening or closing. Reuse the owned session for compatible steps; fresh session for required isolation. For QA always launch headed, use approved non-production targets/accounts/actions and keep engines/batches sequential. Do not use headless fallback or share personal profiles. Close only owned sessions; no broad cleanup. Refer to the QA planner for its evidence/approval contract.

Examples use a placeholder name; replace it consistently:

```bash
playwright-cli -s=task-01 open --headed --browser=chrome https://example.com
playwright-cli -s=task-01 goto https://example.com/page
playwright-cli -s=task-01 snapshot
playwright-cli -s=task-01 click e3
playwright-cli -s=task-01 fill e5 "user@example.com"
playwright-cli -s=task-01 press Enter
playwright-cli -s=task-01 select e9 "option-value"
playwright-cli -s=task-01 check e12
playwright-cli -s=task-01 uncheck e12
playwright-cli -s=task-01 eval "el => el.textContent" e5
playwright-cli -s=task-01 screenshot --filename=evidence.png
playwright-cli -s=task-01 close
```

## Observe and target

Use current refs and returned snapshot changes; avoid requesting the same full tree twice. Use CSS/role/test-ID locators where stable, and refresh stale refs after page changes. Verify outcomes rather than command success. For large pages or exact assertions use supported scoped snapshots, bounded search or concise eval; expand if missing context. A snapshot file path is not the contents; use supported inline output or permitted read access. Never infer visual-only results from DOM alone.

```bash
playwright-cli -s=task-01 snapshot "#main"
playwright-cli -s=task-01 snapshot --depth=4
playwright-cli -s=task-01 snapshot e34
playwright-cli -s=task-01 find "Save" --max-results=10
playwright-cli -s=task-01 --raw eval "document.title"
playwright-cli -s=task-01 click "getByRole('button', { name: 'Submit' })"
```

The optional global `--raw` strips status/generated-code formatting but may retain snapshots, result and errors. Check actual output; do not assume it suppresses snapshots. `--json` returns structured output when needed; avoid unnecessary wrapping. Do not reduce coverage for output savings.

## Diagnostics and advanced tasks

For every browser QA flow or diagnostic task, read `grimoire/diagnostics.md`. Inspect console and broad network activity at meaningful checkpoints, then drill down; preserve unexpected errors and capture evidence before navigation/clearing. For advanced interactions (keyboard/mouse, tabs, uploads, storage, mocking, run-code, video or debugging), read `grimoire/advanced-interactions.md` when needed. Apply the same named-session, permission and target rules to all examples in references; do not execute example URLs or credentials literally.

Read only applicable supporting references:
- Browser lifecycle, attach or profiles: `references/session-management.md`.
- Auth/state reuse: `references/storage-state.md` (not routine isolated QA).
- Custom Playwright code, waits, iframes, downloads: `references/running-code.md`.
- Authorized network mocking: `references/request-mocking.md`.
- Recording evidence: `references/video-recording.md`; for complex failure tracing: `references/tracing.md`.
- Element attributes: `references/element-attributes.md`.
- Running/debugging tests: `references/playwright-tests.md`; generating tests: `references/test-generation.md`; spec-driven workflows: `references/spec-driven-testing.md`.
