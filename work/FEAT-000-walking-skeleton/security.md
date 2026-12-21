# FEAT-000 Security Review

- **Reviewer:** Security Reviewer agent
- **Fix loop:** 0 / 3  (0 = initial review; n = re-review after the n-th G5 fix loop)
- **Scope:** `work/FEAT-000-walking-skeleton/changes.diff` (merge-base `2cc1210` with `master` up to the working tree on `feature/FEAT-000-walking-skeleton`, which includes the QA acceptance tests committed in `b2961a4`)
- **Date:** 2026-12-21

## Verdict

**APPROVE**

Rule: any `blocker` or `major` finding ⇒ CHANGES REQUESTED (gate G5 fails).

There are no blocker or major findings. The attack surface is small: one read-only GET with a validated path variable, no request
bodies, and only the health actuator endpoint. Validation is enforced twice, at the boundary (`@Pattern`) and in the domain
(`AccountId` invariant). Both checks use the same constant. Every error path returns a fixed, generic `detail`. The findings below are
minor. Most of them are for the human to triage or are carry-forward notes for Phase 6.

## Findings

| ID | Severity | Location | Finding | Why it matters (attack / failure scenario) | Suggested fix |
|---|---|---|---|---|---|
| S-1 | minor (accepted risk, for the record) | `pom.xml:11-13` | `spring-boot-starter-parent` 3.5.16 is past open-source support (design §12 T1). No harness dependency-scan output was given in the brief, so no CVE check was done here. | If a CVE is published in Boot, Spring Framework 6.2, Tomcat or Jackson, it may get no public fix. An attacker who can reach the service could exploit it. The human accepted this for a kata with no real data. | No action for FEAT-000. Before any real use, or at the latest before Phase 6 handles money, add a dependency scan (e.g. OWASP dependency-check) to the harness and revisit Boot 4 through an ADR. |
| S-2 | minor (authorization assumption, for human triage) | `api/AccountController.java:22-25` | There is no access control, so any client can look up any identifier. The 200/404 vs 400 distinction makes account enumeration possible. Out of scope by the approved story (Q4) and noted in design §7. | Once accounts exist (Phase 6), an unauthenticated client can script requests to find valid account identifiers, and later read balances or move money for them. No rate limit slows this down. | No action now. Before FEAT-001 adds balance data, decide on authentication and authorisation (per-customer ownership checks) and rate limiting, and record the decision as an ADR or story. |
| S-3 | minor | `api/ApiExceptionHandler.java:480-484` (`handleUnexpected`) | The catch-all `@ExceptionHandler(Exception.class)` logs **every** unhandled exception at ERROR with a full stack trace. That includes client-caused I/O failures that the base class does not handle, such as a client abort or broken pipe while the response is being written. | A client that keeps opening and dropping connections can fill the logs with ERROR stack traces. That costs disk and hides real incidents (log flooding). Low impact today. | Consider handling client-disconnect I/O exceptions separately and logging them at DEBUG, or rate-limiting the ERROR log. Keep the response generic either way. |
| S-4 | minor | `api/ApiExceptionHandler.java:497-510` (`handleExceptionInternal`) | 5xx outcomes produced by the base class (for example `HttpMessageNotWritableException`, `MissingPathVariableException`, `AsyncRequestTimeoutException` → 503) get a generic body, which is correct. They are **not** logged server-side, though. Design §5 rule 4 and planning NFR-10 expect unexpected failures to be logged once at ERROR. Design §5 rule 2 also says to remove `properties`; the code does not clear them. Spring's built-in exceptions set none today. | An operator cannot see server-side failures on the base-class path, so a real fault goes unnoticed. If a future Spring version adds `properties` to a built-in ProblemDetail, that information would reach the client unfiltered. | In `handleExceptionInternal`, log at ERROR when `statusCode.is5xxServerError()`. Also clear `problem.getProperties()` (e.g. `problem.setProperties(null)`), as design §5 rule 2 says. |
| S-5 | minor (Phase 6 carry-forward) | `infrastructure/InMemoryAccountRepository.java:681-684` | `save` is an unconditional `put` (last write wins). That is safe today because `Account` is immutable and has no balance. | Phase 6 deposit/withdraw built as `findById` → compute new balance → `save` would be a non-atomic read-modify-write. Two concurrent deposits on the same account would lose one of the updates (lost update, money disappears). | Not a FEAT-000 defect. FEAT-002/003 designs must use an atomic per-account update (e.g. `ConcurrentMap.compute`, or a per-account lock with check-and-update inside it), as ADR-0005 requires. Do not use `save` in a read-modify-write. |
| S-6 | minor | `api/ApiExceptionHandler.java` (whole class), `application.properties` | `instance` reflects the client's request path in error bodies. Design §7 accepts this. It is JSON-encoded and served as `application/problem+json`, so this review found no injection vector. | If a future client renders `instance` as HTML without escaping, a crafted path could become reflected XSS. Low risk for an API with no browser UI. | No action now. If a browser front end is ever added, make sure it escapes `instance`, or drop `instance` from error bodies. |

### Severity definitions

- **blocker:** incorrect behaviour, data/money loss, security vulnerability, or ADR violation
- **major:** missing test for an AC/BR, broken convention with real impact, poor error handling
- **minor:** style, naming, readability. Does not block; the SE may defer it with a reason.

## Checked

- [x] Implements every AC in the story (security-relevant ACs: AC-3, AC-7, AC-8, AC-9, AC-12, AC-13, AC-14 have tests that assert no internals leak)
- [x] Conforms to the design and ADRs (ADR-0005: domain port with a `ConcurrentHashMap` implementation; ADR-0003: Maven; no Phase 6 code)
- [x] Conventions (`docs/conventions.md`): boundary and domain validation, Problem Details for every error, no new dependencies beyond the G2-approved list
- [x] Security:
  - **Input validation:** `^[A-Za-z0-9-]{1,64}$` is bounded and has no nested quantifiers, so it is not a ReDoS risk. `Matcher.matches()` matches the whole string, so a trailing `\n` is rejected (unit test covers it). Validation is checked at the boundary and in the domain. There are no request bodies, so there is no mass assignment or deserialisation surface.
  - **Money precision:** not applicable. There is no money, balance or `double`/`float` anywhere.
  - **Concurrency:** immutable records and a `ConcurrentHashMap`. There is no read-modify-write, and a concurrent unit test exists (S-5 is the Phase 6 warning).
  - **Information disclosure:** fixed `detail` strings. The 500 handler never copies `ex.getMessage()`. `server.error.include-*` are set to never/false and whitelabel is off. Actuator uses `access.default=none`, exposes only health, sets `show-details`/`show-components` to never, and turns discovery off. Exception messages never contain the rejected input (`InvalidAccountIdException`), which also prevents log forging.
  - **Dependencies and configuration:** all versions are pinned and match design §10. There are no secrets in code or config. Boot EOL is the accepted risk in S-1.
  - **Authorization:** absent by approved scope. Flagged in S-2 for triage.

## Resolved from previous iteration

| ID | Status |
|---|---|
| (none; initial review) | |
