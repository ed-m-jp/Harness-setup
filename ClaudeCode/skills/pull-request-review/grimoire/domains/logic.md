# Logic review

Check whether the change meets requirements and preserves invariants, contracts and lifecycle behavior.

- Trace changed control flow: conditions, defaults, null handling, boundaries and side effects.
- Verify reachable states against their readers, writers and transitions, including background jobs and external consumers.
- Check atomicity, concurrency, ordering, idempotency, retries, cache invalidation and consistency.
- Trace changed interfaces, schemas, payloads, types and configuration to all relevant consumers, including dependent repositories where applicable. Use current, authorized sources; report unavailable consumers.
- Verify client/server state synchronization and asynchronous updates when affected.
