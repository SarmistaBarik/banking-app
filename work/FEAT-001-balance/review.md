# FEAT-001 Code Review

- **Reviewer:** Code Reviewer agent
- **Fix loop:** 0 / 3  (0 = initial review; n = re-review after the n-th G5 fix loop)
- **Scope:** `master` merge-base `6ddfed5` → working tree on `feature/FEAT-001-balance` (head `0147f6c` plus uncommitted/untracked files, i.e. the G4 fix-loop work committed later as `5e1c8a5`), as given in `work/FEAT-001-balance/changes.diff`
- **Date:** 2026-12-21

## Verdict

**APPROVE**

Rule: any `blocker` or `major` finding ⇒ CHANGES REQUESTED (gate G5 fails).

There are no blocker or major findings. The change follows design sections 2 to 9 closely:

- `Money` matches ADR-0011 exactly: a record, scale 2 via `RoundingMode.UNNECESSARY`, rejection of `null`, negative values and scale > 2, no `double`, a fixed exception message, and `plus`/`minus` routed through the constructor.
- `update` is built on `computeIfPresent` with the `checked` guard, and the port carries the full Javadoc contract.
- The balance endpoint reuses `getAccount`, sends `Cache-Control: no-store` and returns exactly three string properties.
- Handler rules 6 to 8 are implemented and unit-tested.
- Layering `api → application → domain ← infrastructure` holds. `domain` has no framework imports, and `SampleAccounts` is in `infrastructure`.
- There is no deposit or withdraw code and no new dependency.

All findings below are minor. The SE may fix or defer them.

## Findings

| ID | Severity | Location | Finding | Why it matters | Suggested fix |
|---|---|---|---|---|---|
| R-1 | minor (+ design concern for principal-engineer) | `src/main/java/com/banking/app/api/UnknownHealthPathFilter.java` | This production component was added in G4 fix loop 1. It is not in the approved design (§4 lists the api changes and does not mention it). Judged fit overall: it sits in the right layer (api, web concern), it delivers the behaviour the design itself requires (§8 R-5: 404 `application/problem+json` for `/actuator/health/*`), it adds no dependency, it is unit-tested, and the deviation is documented in `implementation-notes.md`. Weaknesses: **(a)** Its premise "no health groups are configured" can be made false without any config change. Spring Boot automatically enables the `liveness`/`readiness` probe groups when it detects Kubernetes (`management.endpoint.health.probes.enabled` is implied on that platform). The filter would then answer real probes with 404, and the pods would restart in a loop. **(b)** It writes the Problem Details JSON by hand, so its body has no `instance` member, unlike every other 404 problem, and the format is defined in two places. **(c)** It matches on the raw `getRequestURI()`, so variants such as `/actuator/health;x/liveness` or `//actuator/health/liveness` bypass it and fall back to the actuator's empty 404. The impact is cosmetic, with no disclosure. **(d)** The actual HTTP behaviour of `/actuator/health/` (trailing slash), which the filter deliberately passes through, is not asserted by any acceptance test. | (a) This is a latent operational failure that is not reachable in the kata today. (b, c) are about consistency and robustness. The mechanism was never approved at G2, and this review should not ratify it alone. | **Principal-engineer:** record the filter in the design (or a design addendum) and decide whether to pin `management.endpoint.health.probes.enabled=false` in `application.properties`, so that the filter's premise is enforced rather than assumed (this is a config change, so it needs the design). **SE (optional):** build the body with `ProblemDetail.forStatusAndDetail` plus the context's `ObjectMapper`, or set `instance`. Match on `request.getServletPath()`/`getPathInfo()` rather than the raw URI. |
| R-2 | minor | `src/test/java/com/banking/app/application/AccountQueryServiceTest.java` (lines 29, 38) | Design §8 traceability for AC-5 asks for a unit test proving that the service "never calls `save`/`update`". The tests still verify only `never().save(any())`, and the new `update` port method is not covered. | BR-6 (read-only) is the core of AC-5. The acceptance test `ac5_readOnly` checks the stored state afterwards, so the risk is low. Still, a future `update` call in the service would not be caught at unit level. | Add `verify(repository, never()).update(any(), any())`, or use `verifyNoMoreInteractions(repository)` after the `findById` verification. |
| R-3 | minor | `src/test/java/com/banking/app/acceptance/BalanceAcceptanceTest.java` (`ac7_edge_noIdentifier`) | It asserts `isIn(400, 404)`, the same loose-assertion pattern that FEAT-000 R-6 asked to remove. | It hides which contract applies. Design §2 does not define `/accounts//balance`, so the observed status should be asserted exactly and recorded. | Observe the status, assert it exactly and note it in `qa-report.md`. Owner: qa-engineer. |
| R-4 | minor | `src/test/java/com/banking/app/acceptance/ApplicationStartupAcceptanceTest.java` (`ac3_otherActuatorEndpointsDoNotExist`) | FEAT-000 R-5 is only partly resolved. The health sub-paths now assert 404 and `application/problem+json`, but the other 404 cases (`/actuator`, `/actuator/env`, and so on) still assert only the status, not the problem content type. Design §8 R-5 says "and the other 404 cases". | The Problem Details contract is unchecked for these paths. | Assert `application/problem+json` for every path in the loop. Owner: qa-engineer. |
| R-5 | minor | `src/test/java/com/banking/app/api/ApiExceptionHandlerTest.java` (`validationOn`, lines 43-50); `ApplicationStartupAcceptanceTest.java` (line 100, plus existing `org.springframework.http.HttpMethod`/`HttpEntity` and `org.skyscreamer...` FQNs) | The FEAT-000 R-7 clean-up removed one inline FQN, but the new helper introduces more: `org.springframework.validation.method.ParameterValidationResult` (twice) and `java.util.Arrays`. `java.net.URI.create` is also inline in the acceptance test. | Readability only. It regresses the R-7 intent. | Use imports. Owner: SE for `ApiExceptionHandlerTest`, qa-engineer for the acceptance test. |
| R-6 | minor | `src/test/java/com/banking/app/acceptance/AccountLookupAcceptanceTest.java` (comment in `ac9_disallowedCharacterRejected`) | The comment attributes the `AC%2F1` → 400 result to "Tomcat/Spring", but this test runs through MockMvc, where Tomcat is not involved. The 400 comes from Spring decoding the path segment to `AC/1` and failing `@Pattern`. Over real HTTP, Tomcat rejects `%2F` itself, also with 400 but with a different body source. | A misleading comment about where the rejection happens could mislead the FEAT-002/003 path designs. | Reword it: "MockMvc: Spring decodes the segment to `AC/1`, which fails `@Pattern`. Over real HTTP, Tomcat rejects an encoded slash with 400." Owner: qa-engineer. |
| R-7 | minor | `src/main/java/com/banking/app/domain/Money.java` (`of`, compact constructor) | `Money.of` accepts exponent notation (`"1E+3"` → `1000.00`). An extreme exponent (`"1E+999999999"`) would make `setScale(2, …)` allocate a huge number. This is not reachable in FEAT-001, because no client input reaches `Money`. | FEAT-002/003 will feed client input to it. ADR-0011 already says FEAT-002 decides the boundary syntax (e.g. `^[0-9]+(\.[0-9]{1,2})?$`), which would close both points. This is recorded here so that the follow-up is not lost. | No change now. FEAT-002's design must validate the amount string at the API boundary before calling `Money.of`. Owner: principal-engineer (FEAT-002 design). |
| R-8 | minor | `docs/requirements/business-rules.md` (header and intro) | `Status: Awaiting approval (G1, with FEAT-001)` is stale, because the story was approved at G1. The intro says "BR-6 to BR-9 restate…" and "BR-9 to BR-17 incorporate…", which overlap on BR-9. | This document is the source of truth for BRs that FEAT-002/003 will cite. A stale status confuses later readers and gates. | Set the status to Approved with the date, and fix the range wording. Owner: product-owner. |

### Severity definitions

- **blocker:** incorrect behaviour, data/money loss, security vulnerability, or ADR violation
- **major:** missing test for an AC/BR, broken convention with real impact, poor error handling
- **minor:** style, naming, readability. Does not block; the SE may defer it with a reason.

## Checked

- [x] **Implements every AC in the story.** All 14 FEAT-001 ACs have their own acceptance test whose display name starts with `FEAT-001 AC-n:`. No FEAT-000 label was counted.
  - In `BalanceAcceptanceTest`: AC-1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13 and 14.
  - In `UnexpectedFailureAcceptanceTest#feat001Ac12_balanceFailureDoesNotLeak`: AC-12.
  - Each test asserts the AC outcome rather than just calling the endpoint. Strict JSON equality is used for AC-1/3/4/14. AC-2 checks the raw-string `"amount":"100.00"`. AC-7 to AC-12 check "states no balance" through `doesNotContain("amount","currency")`. AC-9/10 assert exactly 400 with the identifier detail, and AC-11 asserts exactly 404 with a 64-character id that nobody seeds. AC-6 goes through the `update` seam and restores the balance in `finally`, as design §8 prescribes.
  - The shared-context isolation rule is respected: no test seeds a sample account, and the mutating tests restore in `finally`.
- [x] **Conforms to the design and ADRs.**
  - ADR-0011: `Money` shape, normalisation, currency constant, `toPlainString()` string amounts. Record `equals` is valid because the scale is always 2; ADR-0011 overrides conventions §3 "compareTo" here.
  - ADR-0005: in-memory `ConcurrentHashMap`, atomic per-account `update`.
  - Design §4: two constructors with the no-arg one used by Spring, the duplicate-id check, the `checked` guard against a `null` return deleting the mapping, and the unchanged `AccountQueryService`.
  - Design §5 rules 6 to 8: fixed detail and `setProperties(null)`, ERROR log once for 5xx (the test asserts exactly one occurrence), `DisconnectedClientHelper` returning `null`, per-parameter validation detail. The vacuous `allMatch` on empty results is documented in `implementation-notes.md` and not reachable today.
  - The only deviation is `UnknownHealthPathFilter` (R-1).
- [x] **Conventions (`docs/conventions.md`).**
  - Records, immutability and constructor injection are used throughout, and `domain` stays framework-free.
  - Money is `BigDecimal` built from `String` only. There is no `double`/`float` anywhere in the diff.
  - Concurrent tests exist for balance updates: 8×500 with no lost update, and readers seeing no torn balance, at unit level, plus an HTTP-level variant.
  - Test names follow `should…_when…`. Two exceptions are `MoneyTest.shouldAddAndSubtractExactly` / `shouldReportEuro` and the filter test names (`unknownHealthSubPathGetsGeneric404Problem`). These are trivial naming nits and are not raised as findings.
- [x] **Money handling:** exact `BigDecimal` arithmetic, scale > 2 rejected and never rounded, negatives impossible at the type level (BR-13 as defence in depth), and very large values accepted (BR-15/16).
- Note on scope (not a finding): the diff also contains orchestrator and human-owned changes: the `CLAUDE.md` phase line, the FEAT-000 `state.json`/`log.md` closure, and the ADR-0011/README files from G2. These were not reviewed as code.

## Resolved from previous iteration

These are the FEAT-000 findings (`work/FEAT-000-walking-skeleton/review.md`) that the FEAT-001 design says are fixed.

| ID | Status |
|---|---|
| FEAT-000 R-1 (framework 5xx not logged, `case 500` untested) | **Resolved.** `handleExceptionInternal` logs 5xx once at ERROR. `shouldFixDetailClearPropertiesAndLogOnce_when500FromFramework` asserts `UNEXPECTED_DETAIL` and exactly one log line, and the 503 test covers the default branch. |
| FEAT-000 R-2 (`ProblemDetail.properties` not cleared) | **Resolved.** `problem.setProperties(null)`, asserted in the same test. |
| FEAT-000 R-3 (all method-validation failures reported as invalid id) | **Resolved.** The detail is per parameter (`allMatch` on `"id"`), with tests for both `id` only and `id` plus another parameter. AC-9/10 prove end to end that the parameter name is available at runtime. |
| FEAT-000 R-4 (double-encoded percent inputs, loose `AC%2F1` assertion) | **Resolved.** `URI.create(...)` is used in `AccountLookupAcceptanceTest`, `ApplicationStartupAcceptanceTest` and `BalanceAcceptanceTest`, with exact 400 per case including `AC%2F1`. The comment wording is inaccurate (R-6 above). |
| FEAT-000 R-5 (health sub-path status and problem content type) | **Partly resolved.** The health sub-paths now assert 404 and `application/problem+json` (made true by `UnknownHealthPathFilter`). The other 404 cases still lack the content-type assertion (R-4 above). |
| FEAT-000 R-6 (`POST /accounts` `isIn(404, 405)`) | **Resolved.** Exactly 404 with the generic detail. The same loose pattern reappears in the new `ac7_edge_noIdentifier` (R-3 above). |
| FEAT-000 R-7 (inline FQN `mock`, test name, unneeded `throws`) | **Resolved as specified.** There is a static import for `mock`, `shouldExposeOnlyIdentifier_whenInspected`, and `throws Exception` is gone from the two tests that did not need it (the remaining ones call `handleException`, which declares it). New inline FQNs were introduced (R-5 above). |
