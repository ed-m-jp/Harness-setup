---
name: QA before every PR
description: Always verify affected behaviour before handing over PR text or opening a PR; use dev/browser QA for affected user-facing flows
metadata:
  type: feedback
---

ALWAYS do QA of a change before the PR exists: before writing the PR title/description, before opening a draft, before saying "ready". Follow qa-planner and its evidence contract. Choose checks by affected behaviour and downstream consumers, not file type. Backend-only changes still require browser regression QA when user-facing flows are affected. Ask Edward to sync/build when needed; don't skip required dev QA because sync is pending.

**Why:** Edward, 2026-12-07: "ALWAYS do local QA before even creating the PR, most of the time I need to sync and build for you still but we will always want to QA first." Dev QA on earlier PRs caught bugs the tests missed (shadowed DTO messages, a 500 from an `attributes()` instance method).

**How to apply:**
- When code is written and checked (lint/static analysis), the next step is QA, not the PR text. Say what needs syncing/building, wait for "synced", then QA.
- Propose the QA scope first (reads, invalid submits, safe or reversible writes) and get an OK before any write on the shared box.
- Hand over the commit message and PR description only after QA, with actual evidence in the Test Plan / Screenshots. Meaningful non-browser evidence is valid when browser QA is not required; never waive a required regression.
