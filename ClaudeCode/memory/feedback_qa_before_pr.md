---
name: QA before every PR
description: Verify affected behavior before PR preparation or opening; dev/browser QA when user-facing flows are affected.
metadata:
  type: feedback
---

Edward explicitly requires QA before drafting PR title/description, opening a draft or saying "ready". After lint/static checks, run independent QA under qa-planner and its evidence contract. Select tests by affected behavior and downstream consumers, not file type. Backend changes need browser regression QA when user-facing flows are affected. Dev QA previously caught shadowed DTO messages and a 500 from an attributes() instance method.

For required builds/syncs, use authorized devsync with its dry-run/deletion/build safeguards; confirm deployment of the intended revision before QA. Don't skip required dev QA because sync is pending. Propose QA scope (reads, invalid submits, safe/reversible writes); shared-box writes including sync require existing or new explicit approval. Ask only for missing permissions, configuration or material decisions, not previously approved actions.

Hand over commit/PR text after QA. Follow create-pr's fixed Test Plan text; report actual verification and remaining checks in the delivery handoff, with relevant evidence in Screenshots and material limitations in What and Why. Use meaningful non-browser evidence when browser QA is not required; never waive required regression coverage.
