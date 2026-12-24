# Performance and cost review

For explicitly scoped standalone audits, include existing issues; for change reviews retain the introduced/worsened/newly reachable filter and exact baseline.

Establish workload, frequency, cardinality and boundedness of relevant paths in the supplied scope.

- Repeated scans, nested growing loops, unnecessary materialization/copies, serialization and unbounded caches, buffers, queues or logs.
- Database/API/filesystem fan-out, N+1 access, repeated blocking calls, missing useful indexes and unnecessary data transfer; consider batching, streaming and bounded work.
- Hot paths, startup latency, resource contention, memory growth and added recurring infrastructure usage.
- Name independent growth dimensions; compare time/memory complexity and round-trip counts before and after. State assumptions and actual bounds.
- Quantify additional operations or resources per request, item or time interval from code. Separate static estimates from measured latency and cost. Use official pricing when quoting prices; never call live cloud services.
- Report constant-factor changes only for meaningful hot-path latency, resource or recurring cost. Propose the smallest equivalent improvement.
