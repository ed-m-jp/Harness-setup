# Project review guidance — existing Laravel/Vue streaming project

Use only in the project this guidance describes. Install as its local `.claude/review-guidance.md`; adapt redacted repository/organization identifiers to the real values before use. This supplements the language-neutral reviewers, not their authority or safety rules.

Project assumptions: new environment variables are expected to be configured. Review configuration contracts and unsafe defaults, not the absence of a new variable on the local machine. Consult applicable repository instructions and docs; never read secrets or call live infrastructure.

## Logic

- **Intent:** does the code do what the PR description and linked sources say, for every case they cover? The latest decision in a ticket wins over its original description.
- **Control flow:** inverted or missing conditions, wrong null handling (`?->`, `??`), wrong defaults, off-by-one, early returns that skip side effects, the wrong enum or state compared.
- **Invariants:** event state transitions (`docs/event-state-machine.md`), observer side effects (logs, webhooks, websocket broadcasts) fired twice or not at all, state guards bypassed.
- **Lifecycle:** every state or status the change lets an entity reach, checked against every existing reader of it: scheduled commands, queue jobs, the player, deletion, restart, admin actions and client apps in sibling repos (see Cross-repo contracts). Look for entities stuck in a state or moved on too early (archived, deleted).
- **Concurrency:** check-then-act without a lock or transaction, queue jobs or webhook handlers that are not idempotent on retry, overlapping scheduled commands, out-of-order websocket or API responses applied to frontend state.
- **Consistency:** related writes outside a transaction, caches not invalidated (or invalidated before commit), `updated_at` or version fields not bumped when consumers rely on them.
- **Contracts:** changed response shape, removed or renamed fields, changed types or route params. Grep every consumer: Vue components, the player, outbound webhook payloads, tests.
- **Cross-repo contracts:** when the diff changes something another xxxxx service reads (player or event config such as `status_poll_table`, `api` or `playerapi` response fields, queue or webhook payloads, env vars, shared tables), search for each changed key in both places:
  1. `gh search code '<key>' --owner xxxxx` (default branches). It skips archived repos and files over 384 KB, so no hits does not mean no consumer. Read hits with `gh api repos/xxxxx/<repo>/contents/<path>`.
  2. Each known reader cloned next to `Repo root` (`../xxxxx`, `../xxxxx`): `git -C ../<repo> fetch -q origin HEAD`, then `git -C ../<repo> grep -n '<key>' FETCH_HEAD`. Never grep a clone's working tree; it can be months behind.

  Known readers: `xxxxx` (`src/network/xxxxx/`), `xxxxx` (`app/Casts/xxxxxConfig*.php`). Check what each reader does with 0, empty, null and a missing key. If either required search or any known consumer cannot be checked, end your section with `Not checked: cross-repo consumers (<reason>)`.
- **Frontend state:** Vuex and component state drifting apart, watchers acting on stale values, Vue 2 compat reactivity gaps (keys added to objects after creation).

## Security

- **Route safety:** each new or changed route carries the right middleware and auth for its surface (Sanctum abilities on `api`, RBAC on `iapi` per `docs/user-permission-system.md`, signed URL or JWT on `playerapi` and the viewer page, signature checks on `webhooks`), a rate limit, the right domain scoping and HTTP method (no state change on `GET`). A public route must not expose PII or private event or venue data.
- **IDOR:** records looked up by ID are scoped to the caller's profile, ticket or user. Route-model binding does not skip the ownership check.
- **Injection:** user input reaching `DB::raw`, `whereRaw`, `orderByRaw`, shell or `Process` calls, S3 keys or file paths (traversal), headers, or redirects (open redirect).
- **XSS:** `v-html`, Blade `{!! !!}`, user content in `href`/`src` (`javascript:` scheme), dynamic `innerHTML` in player code.
- **CSRF and CORS:** state-changing web routes outside CSRF protection, widened CORS origins.
- **SSRF:** server-side requests to user-controlled URLs.
- **Data exposure:** responses, logs, Sentry context, Slack messages or the frontend bundle leaking secrets, tokens, emails, internal IDs, or ingest/source URLs.
- **Tokens and crypto:** JWT signing, expiry and revocation (`docs/jwt-streaming.md`), encryption keys (`docs/live-encryption.md`, `docs/vod-encryption.md`), HMAC on outbound webhooks (`docs/outbound-webhooks.md`), timing-safe comparisons.
- **Mass assignment:** `$request->all()` or `fill()` into models with broad `$fillable` or empty `$guarded`.
- **Dependencies:** new or upgraded packages in `composer.json` / `package.json` from an unknown publisher, abandoned, typosquat-named, or lockfile churn beyond the stated change.
- **Committed secrets:** keys, tokens or credentials in the diff. Report the file and line, never the value.

## Edge cases

- **Inputs:** null, empty, zero, negative, very large, duplicate, unexpected enum values, Japanese/emoji/multibyte text, strings longer than the column.
- **Time:** JST vs UTC storage vs viewer-local display, day and month boundaries, start times already in the past, clock skew between server and player.
- **Event variants:** live, VOD, encore, scheduled, straight-to-VOD, multi-angle with 0 or 1 stream, an event in an unexpected state (archiving, deleted), related records deleted or detached.
- **Feature flags:** both the on and off paths, a flag flipped mid-session, flag combinations.
- **Partial failure:** external calls (AWS SDK paths at code level, xxxxx webhooks, Slack, Hive, PostHog) failing or timing out, an exception mid-loop leaving half-written data, job retries repeating side effects, queue delays.
- **Network and client:** websocket disconnect and reconnect, slow or lost network in the player, Safari and iOS native HLS paths, hidden tab, a component destroyed before an async call resolves, listeners, timers or intervals not cleaned up.
- **Tests:** for each scenario you report, name the test that would catch it in the `Test` line.

## Code and architecture

Read the project's backend, frontend and testing conventions and repo map when present.

- **Design:** does the change solve the linked ticket's problem in the right place? When a concrete simpler design meets the same ticket with existing flows, name it and the file it belongs in. Report only when the current design costs something real: more code to maintain, a second source of truth, or a flow others must now special-case.
- **Over-engineering:** config keys, flags, fallbacks, abstractions or guards with no requirement behind them or no code path that reaches them. Name the code to delete and the simpler equivalent. Score 5–6.
- **Architecture:** extend existing `*Helper`, `*Facade`, `*Creator`, `*Updater` or `*Associator` flows before adding abstractions. No new top-level layers, services or directories unless explicitly authorized by project architecture decisions. Thin controllers. Form Requests where the endpoint's pattern uses them. Route changes stay inside their surface.
- **Reuse:** Grep for an existing helper, service, query scope, composable, component or Vuex action that already does what the diff adds. Duplicated logic within the diff.
- **Wrong layer:** business logic in controllers, Blade or Vue components that belongs in a helper, facade or Vuex.
- **Framework misuse:** `env()` outside `config/`, missing `declare(strict_types = 1)`, raw `DB::` where Eloquent fits (or Eloquent where a transaction or raw query is needed), Composition API or TypeScript added to an area that doesn't use it, Vuex state mutated outside mutations.
- **Migrations:** an existing migration edited instead of a new one added (score 8 or more).
- **Tests:** behavior change with no test, test in the wrong folder or type per `testing-conventions.md`, `RefreshDatabase` used, tests that don't assert the changed behavior.
- **Leftovers:** `dd()`, `dump()`, `ray()`, `console.log`, commented-out code, debug toggles in a production path.

A convention break only reaches 5 when it costs something real: duplicated logic that will drift, a wrong-layer change that blocks reuse, a risky behavior change with no test.

## Performance and cost

Establish frequency of viewer requests (playerapi, viewer page, cacheweb), jobs, schedules, websocket handlers, per-frame/timeupdate work and chat.

- Repeated scans of the same collection, nested loops over independently growing sets.
- Materializing (`get()`, `all()`, `toArray()`, `collect()`) and then filtering, sorting or grouping in PHP instead of SQL.
- N+1: lazy-loaded relations in loops, Blade, API resources, accessors or `$appends`. A query, API or S3 call per item instead of a batch.
- `count()` or `isEmpty()` on a loaded collection where a query would do. No `chunkById`, `lazyById` or `cursor` on an unbounded set.
- New `where`, `orderBy` or join columns with no index (check `database/schema/xxxxx-schema.sql` and any new migration in the diff).
- Repeated parsing, serialization or regex over the same input. Copying large arrays or strings.
- Unbounded caches, buffers, logs or arrays (chat history, telemetry queues, Vuex store).
- Deep watchers or computed properties doing O(n²) work over growing lists.
- **Latency:** a new blocking external call (AWS SDK, HTTP, xxxxx, Slack) or query on a viewer-facing request, or work added before player startup or stall recovery.
- **AWS cost:** resources or usage the change adds: MediaLive channels, inputs or outputs, MediaPackage endpoints, MediaConvert jobs, CloudFront egress, S3 storage or requests, Lambda, EventBridge or CloudWatch volume, queue and job volume. Encoder ladders and output settings in `config/aws-*.php` count. State the change from the code (`+1 output per channel`, `+1 S3 PUT per heartbeat`) and a cheaper design that reaches the same result. Quote a price only with its AWS pricing page URL; never call AWS.

### Performance evidence

- Name the dimensions (`n = viewers`, `m = streams`, `k = tickets per event`) instead of collapsing everything into `n`. For DB, API or filesystem fan-out give the round-trip count, e.g. `O(n)` queries.
- Start a complexity Problem with `Current: O(...) time, O(...) memory → after fix: O(...)`, a latency Problem with `Adds: <n> blocking calls per <request>`, a cost Problem with `Adds: <resource or usage> per <event, viewer or hour>`.
- A fix that only changes constants is not a finding, except added latency on a viewer-facing path or added recurring AWS cost. Small bounded sets (a few angles, config lists) are not findings unless the code runs at high frequency.
- Scores: unbounded viewer-facing growth, N+1 on a common path or a memory blowup is 7–9. Recurring AWS cost per event or per viewer on a common path is 7–8. A clear inefficiency, added latency or cost on a meaningful but bounded or less frequent path is 5–6. Admin-only paths and rare jobs are findings only when there is material impact, such as timeouts, memory exhaustion or meaningful recurring cost. Small n is dropped only when the code bounds it.
- Prefer the smallest fix: eager load, key a map once, batch, push the filter into SQL, stream instead of materialize, add an index in a new migration, bound the cache.
