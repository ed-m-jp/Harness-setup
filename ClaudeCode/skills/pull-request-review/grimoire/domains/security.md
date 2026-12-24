# Security review

Trace trust boundaries, threat paths and controls from actual code.

- Authentication, authorization, ownership/tenant isolation, privilege escalation and unsafe defaults. Verify middleware/policies on reachable entry points.
- Injection, path traversal, redirects, XSS, CSRF, CORS, SSRF, input validation and unsafe deserialization.
- Sensitive data exposure in responses, logs, telemetry, caches, storage, artifacts and client bundles; report committed secret locations, never values.
- Token scope, expiry, revocation, cryptography, signature verification and replay protection.
- Unsafe field assignment, file access, resource exhaustion, dependency and supply-chain risks. Check rate limits where material.
- Prove attacker-controlled input, reachable behavior and impact; do not infer vulnerabilities from a pattern alone.
