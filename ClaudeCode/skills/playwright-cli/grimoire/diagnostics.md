# Diagnostic command reference

Use the same `playwright-cli -s=<name>` prefix throughout. Browser QA diagnostic policy is owned by `harness:qa-agent`; this file supplies syntax and compatibility fallbacks only. Upstream: https://github.com/microsoft/playwright-cli/blob/main/README.md. Optional flags depend on installed release; check command help when uncertain.

| Command after session prefix | Purpose / fallback |
| --- | --- |
| `console warning` | Warnings and errors; plain `console` or supported levels for other messages |
| `requests` | Broad request list |
| `console warning --all`, `requests --all` | Optional retained history across navigation (finite buffers); otherwise inspect more frequently around navigation |
| `requests --static` | Optional successful static assets; report coverage gap if needed but unavailable |
| `requests --filter="/api/.*user"` | Optional targeted URL investigation after broad scan; otherwise inspect the unfiltered list |
| `request N` | Request details, using current tab/session index |
| `request-headers N`, `request-body N`, `response-headers N`, `response-body N` | Targeted details only when needed; avoid sensitive headers/bodies |
| `console --clear`, `requests --clear` | Optional log reset after preserving evidence; otherwise distinguish new/old entries |

For material intermittent failures needing a trace, read `references/tracing.md`; capture only when authorized and keep raw traces private. Never replace actual diagnostic coverage with a filtered list.
