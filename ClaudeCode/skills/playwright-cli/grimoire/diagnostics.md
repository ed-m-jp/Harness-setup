# Browser diagnostics

All browser commands below use the allocated named session. For QA retain headed, approved targets and scenario permissions. Read actual installed CLI version/help; newer flags vary by version. Source: https://github.com/microsoft/playwright-cli/blob/main/README.md (upstream, not a local capability guarantee).

## Observation windows

After auth/setup, capture existing relevant errors and establish a scenario baseline. At meaningful steps, before explicit navigation/tab changes and after navigation or assertions, inspect warnings/errors and broad unfiltered requests. Check again at the scenario outcome. For automatic navigation and multi-step flows, use retained history if supported; buffers are finite and per-tab. On older versions check more frequently, and report lost coverage. Do not claim absence of errors for unobserved windows. Record relevant errors/status/method and actual expected outcome before clearing. Clear only owned session logs after preserving earlier evidence, if supported; otherwise distinguish new from earlier observations. Expected rejected requests/known unrelated noise need contextual classification, not blanket suppression.

```bash
playwright-cli -s=task-01 console warning
playwright-cli -s=task-01 requests
# Optional supported flags: retained history across navigation, including prior entries
playwright-cli -s=task-01 console warning --all
playwright-cli -s=task-01 requests --all
# Inspect static assets when relevant (e.g. CSS/script/image regressions)
playwright-cli -s=task-01 requests --static
# After broad scan, narrow the investigation to a relevant URL pattern
playwright-cli -s=task-01 requests --filter="/api/.*user"
# Number from the actual request list in the current session/tab
playwright-cli -s=task-01 request 5
playwright-cli -s=task-01 response-body 5
# Only after recording prior evidence, if supported
playwright-cli -s=task-01 console --clear
playwright-cli -s=task-01 requests --clear
```

If a flag is unsupported, use basic console/requests, inspect individual relevant entries and state limitations. Use `request-headers`, `request-body`, `response-headers` or `response-body` only when needed and safe; prefer method/status and a small relevant redacted result over full detail. Do not dump cookies, auth headers, sensitive bodies or credentials; do not persist or share sensitive diagnostic files. Check info/log messages when the acceptance criterion requires them. Filtering and raw output are efficiency tools, never the sole failure scan. If default requests omit needed static resources, use --static when supported; otherwise record the limitation.

## Larger or intermittent failures

Use approved bounded tracing only for material gaps that cannot be resolved with normal evidence; read `references/tracing.md` when needed, capture before the failure and stop promptly. Traces can contain sensitive network/state data; keep private and do not attach raw traces to PRs. When older versions lose relevant navigation evidence, a safe authorized reproduction or inspection of an approved trace may resolve it. If not, report required evidence as missing. Do not silently rerun writes. No blanket shell pipes or file reads for the browser-only QA agent.

Report per scenario actual console/network observations (including what was checked when clean), relevant method/status/URL with sensitive parts redacted, impact and any unobserved window. A successful screenshot is not evidence that requests or console were clean.
