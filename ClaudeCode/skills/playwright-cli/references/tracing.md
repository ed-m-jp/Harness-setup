# Tracing

Capture detailed execution traces for authorized debugging when normal evidence is insufficient. Traces may contain sensitive DOM/network/auth data; keep private. Use the same owned session name on every command; QA always headed and limited to permitted non-production actions.

## Basic Usage

```bash
# Open a browser session before starting a trace
playwright-cli -s=trace-task open --headed

# Start trace recording
playwright-cli -s=trace-task tracing-start

# Perform actions
playwright-cli -s=trace-task goto https://example.com
playwright-cli -s=trace-task snapshot

# Stop trace recording
playwright-cli -s=trace-task tracing-stop
```

## What a Trace Captures

Look for the path printed by `tracing-stop`. The default `.playwright-cli/traces/` directory contains the action log (`trace-{timestamp}.trace`), the network log (`trace-{timestamp}.network`), and a `resources/` directory of cached assets used for replay.

Captured per step:

- **Actions** — clicks, fills, hovers, keyboard input, navigations.
- **DOM** — full snapshot before and after each action.
- **Screenshots** — visual state at each step.
- **Network** — all requests/responses with headers, bodies, sizes, and timing (DNS, connect, TLS, TTFB, download), including failures.
- **Console** — all `console.log`/`warn`/`error` messages.
- **Timing** — precise timing for each operation.

Compared to video/screenshots, a trace is the only one offering step-by-step replay with DOM and network inspection (video is best for demos, screenshots for quick capture).

## Use Cases

- **Debugging failed actions** — inspect the DOM state at the moment a click/fill failed.
- **Analyzing performance** — view the network waterfall to find slow resources.
- **Capturing evidence** — record a complete user flow for documentation.

```bash
playwright-cli -s=trace-task open --headed
playwright-cli -s=trace-task tracing-start
playwright-cli -s=trace-task goto https://app.example.com
playwright-cli -s=trace-task snapshot
# Reproduce the failing action using the target from the snapshot.
playwright-cli -s=trace-task tracing-stop
```

## Notes

- Start tracing before the problem — trace the entire flow, not just the failing step.
- Tracing adds overhead, and large traces consume significant disk space. Retain only as needed; clean up only verified owned artifacts with authorized tools. Never delete shared trace directories or other runs' files.
- Some dynamic content may not replay perfectly.
