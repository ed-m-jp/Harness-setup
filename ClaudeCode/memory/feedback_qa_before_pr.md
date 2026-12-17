---
name: QA before every PR
description: Always QA a change in the running app (dev box) before handing over PR text or opening a PR; offer it, don't wait to be asked
metadata:
  type: feedback
---

ALWAYS do QA of a change before the PR exists: before writing the PR title/description, before opening a draft, before saying "ready". Ask Edward to sync and build to the dev box when that is needed, then QA there; don't skip QA because a sync is pending.

**Why:** Edward, 2026-12-07: "ALWAYS do local QA before even creating the PR, most of the time I need to sync and build for you still but we will always want to QA first." Dev QA on earlier PRs caught bugs the tests missed (shadowed DTO messages, a 500 from an `attributes()` instance method).

**How to apply:**
- When code is written and checked (lint/static analysis), the next step is QA, not the PR text. Say what needs syncing/building, wait for "synced", then QA.
- Propose the QA scope first (reads, invalid submits, safe or reversible writes) and get an OK before any write on the shared box.
- Hand over the commit message and PR description only after QA, with the QA results and evidence in the Test Plan / Screenshots.
