---
name: testing
description: Select and execute relevant tests and build checks for a change, with regression evidence.
---

# Testing

Verify changed behaviour and affected contracts using the project's existing scripts and test conventions. Inspect callers, consumers, shared dependencies and existing tests; choose the smallest set that actually covers the risk, not just the edited test file.

- For changed behaviour, add or update appropriate automated regression coverage, or record why existing coverage is sufficient or automation is impractical. Manual QA alone does not waive this requirement.
- For bugs, reproduce and capture failing-before/passing-after evidence when practical. If reproduction is unavailable, explain why and verify the original trigger after the fix.
- Cover relevant success, failure, boundary and downstream regression paths. Expand to related suites or integration/build checks when shared code, contracts, configuration or dependencies change. Use lint/static checks where relevant; they do not prove runtime behaviour.
- For material performance changes, compare the relevant metric against a baseline under comparable conditions and an agreed threshold.
- Use approved test environments and existing tool permissions. Network access does not authorize production access, shared writes or destructive test setup. Verify the test target before execution.

Record exact commands, actual results/exit status, evidence, scope/revision and skipped or blocked checks with reasons. CI may supplement evidence but unrun or required blocked checks are not a pass. Reuse current applicable results in QA; rerun affected checks after changes. Testing does not replace required affected-surface QA.
