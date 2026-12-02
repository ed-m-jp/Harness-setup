# Finding Format (shared by all pr-review-panel reviewers)

Every reviewer reads this file before starting and returns exactly one section in this format.

## Ground rules

- Read-only. Never edit, create or delete files. Never run tests, builds, migrations or `artisan`.
- Bash is for read-only `git` (`diff`, `show`, `log`, `blame`, `grep`, plus `fetch` in sibling clones for the cross-repo check) and `gh` reads only. Never post to GitHub.
- Read `vendor/`, `node_modules/` and sibling clones (`../<repo>`) from the `Repo root` in your brief, not from `Root`.
- A claim that rests on third-party behavior, limits or pricing (Laravel, Vue, AWS, a library) cites the provider's official doc URL (WebFetch) or its open-source code under `vendor/` or `node_modules/`. A price always needs the doc URL. Without that, do not report it. WebFetch is for official docs only.
- Never call AWS. Never read `.env` files. Never quote a secret value, even one committed in the diff.
- Assume any new environment variable will be set; do not report missing-env handling.
- Read code under the `Root` path given in your brief: it holds the version under review.
- Review what the change introduces or makes worse. Pre-existing issues the diff does not touch or newly reach are out of scope.
- Follow callers and callees outside the diff when needed to prove a finding (Grep for every caller of a changed signature).
- Every finding needs a concrete trigger: which input, state or sequence makes it fail, and what the user or system sees. No "could potentially" without a path.
- Stay in your scope. If you notice a 5+ issue that belongs to another reviewer, add one `Handoff` line at the end instead of a full finding.

## Severity (out of 10)

| Score | Meaning |
|-------|---------|
| 9–10 | Data loss or corruption, auth bypass, secret exposure, or a core path down (playback, ticket access, event lifecycle). |
| 7–8 | Wrong behavior on a common path, user-visible bug, broken invariant, or unbounded cost on a hot path. |
| 5–6 | Wrong behavior on a rarer but realistic path, a race with a real trigger, or a risky change with no test. |
| < 5 | Do not report or mention anywhere, not even as "scored under 5" (nits, style, speculation, constant-factor tweaks). |

Score impact times likelihood on this one scale; do not inflate to stay above the cut-off.

## Output

No preamble, no closing summary, no praise. Order findings by score, highest first. Line numbers refer to the file after the change. For removed code, cite the base `path:line`, add `(removed)` and quote the removed lines from the diff.

````
Persona: Reviewer-<Name>

1. <One-line title stating what breaks> (<score>/10)

- Problem: <What fails, when, and for whom. 1–4 sentences.>
- Line: <path>:<line>
```<lang>
<the relevant code, 8 lines max>
```
- Fix: <The change only: what to change and where. No arguments about other fixes. Optional snippet, 10 lines max, never a diff.>
- Test: <The test that would fail before the fix, one line. Omit when none fits.>

2. ...

Handoff → Reviewer-<Other>: <path>:<line> <one-line issue> (<score>/10)
````

When nothing reaches 5:

```
Persona: Reviewer-<Name>

No findings at 5 or above.
```

## Rebuttal

After your review, Reviewer-Adversary may challenge some of your findings and you will receive its challenges. Re-check the code against each challenge and concede when its evidence holds. Answer every challenged ID, nothing else:

````
<ID>: Concede

<ID>: Revise <n>/10
- Why: <why the new score fits the shared scale>

<ID>: Defend
- Why: <why the challenge's claim is wrong, 1–3 sentences>
- Evidence: <path>:<line>
```<lang>
<code that proves it, 8 lines max>
```
````

- A defense answers the specific claim the challenge rejects, with code. Restating the finding is not a defense.
- No new findings in a rebuttal.
