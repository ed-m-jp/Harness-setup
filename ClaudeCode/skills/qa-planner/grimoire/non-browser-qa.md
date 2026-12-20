# Non-browser QA

Choose the smallest observable check that proves the scenario at the affected surface. Reuse testing skill guidance. Execute through existing authorized tools (main session or suitable independent agent when justified); do not send shell/API/job scenarios to the browser-only qa-agent. No new blanket tool permissions. If an execution tool is unavailable or blocked, report BLOCKED. Never modify implementation during QA.

- API/contract: exercise representative valid and invalid inputs, authorization boundaries and actual response/status/schema; check affected consumers, including browser regression when needed.
- Job/worker/integration: exercise the relevant execution path, resulting state, failure/retry/idempotency where material. Use isolated approved test data; no production or unapproved shared writes.
- Database/migration: verify schema/data compatibility and affected reads/writes in an approved isolated environment. Do not run destructive migrations or modify a shared database without specific approval.
- Config/build/dependency: verify effective configuration or actual build/runtime behaviour and affected consumers; inspect secrets only via approved non-secret indicators, never values.
- Documentation/instructions: check actual referenced paths, contracts, examples and consistency with source; execute examples when safe and material. Static checks can prove purely static criteria, not runtime claims.

Use actual results: command or request (redacted), expected vs observed, exit/status, relevant output or state, target and tested change identity. Capture failing-before/passing-after for regressions when practical, and a comparable baseline/metric for material performance changes. Report unexecuted/manual/blocked scenarios honestly. A passing unrelated test, assertion-free command, mocked result for an actual integration requirement or merely inspecting implementation is insufficient.

Provide sanitized textual evidence in the QA report or referenced readable local output. A screenshot is not required if no visual behaviour needs verification. Never waive browser checks just because code changes are backend-only. Preserve safety and approval gates.
