# FEAT-000 Code Review

- **Reviewer:** Code Reviewer agent
- **Fix loop:** 0 / 3  (0 = initial review; n = re-review after the n-th G5 fix loop)
- **Scope:** `master` merge-base `2cc1210` → working tree on `feature/FEAT-000-walking-skeleton` (head `b2961a4`), as given in `work/FEAT-000-walking-skeleton/changes.diff`
- **Date:** 2026-12-21

## Verdict

**APPROVE**

Rule: any `blocker` or `major` finding ⇒ CHANGES REQUESTED (gate G5 fails).

No blocker or major findings. The change follows the approved design closely. Layering is clean: `domain` has no framework imports, `infrastructure` depends only on `domain`, and the controller calls only the service. There is no Phase 6 scope creep: no money, balance or create endpoint. Every AC has at least one acceptance test that asserts its outcome. The findings below are minor and can be fixed now or deferred with a reason.

## Findings

| ID | Severity | Location | Finding | Why it matters | Suggested fix |
|---|---|---|---|---|---|
| R-1 | minor | `src/main/java/com/banking/app/api/ApiExceptionHandler.java` (`handleExceptionInternal`, `fixedDetail` `case 500`) | 5xx responses built by the base class (for example `MissingPathVariableException`, `HttpMessageNotWritableException`, `ConversionNotSupportedException`) get the generic detail but are never logged at ERROR. Only `handleUnexpected` logs. No unit test covers the `case 500` branch of `fixedDetail`. | Design §5 rule 4 and planning NFR-10 say unexpected failures are logged once at ERROR with the stack trace. A framework-raised 500 would currently fail silently on the server side. | In `handleExceptionInternal`, log `ex` at ERROR when `statusCode.is5xxServerError()`. Add a handler unit test that passes a 500 status through `handleExceptionInternal` and asserts `UNEXPECTED_DETAIL`. |
| R-2 | minor | `ApiExceptionHandler.java` (`handleExceptionInternal`) | Design §5 rule 2 reads "Remove nothing else Spring sets except `properties`". The override replaces `detail` but leaves `ProblemDetail.properties` as they are. | Spring's built-in exceptions set no properties today, so there is no leak now. A future `ErrorResponseException` subclass or `ResponseStatusException` that adds properties would pass them through unfiltered, against BR-5. | Call `problem.setProperties(null)`, or clear the properties, next to `setDetail`. Alternatively ask the principal-engineer to clarify the rule's wording. |
| R-3 | minor | `ApiExceptionHandler.java` (`handleHandlerMethodValidationException`) | Every `HandlerMethodValidationException` is mapped to the account-identifier detail, whatever parameter failed. | This is correct now, because the only validated parameter is `{id}`. Once Phase 6 adds validated parameters (for example an amount), they would wrongly be reported as an invalid identifier. | Leave it for FEAT-000. Record a note (a code comment or implementation notes) so that Phase 6 designs a per-parameter detail. |
| R-4 | minor | `src/test/java/com/banking/app/acceptance/AccountLookupAcceptanceTest.java` (`ac9_disallowedCharacterRejected`); `ApplicationStartupAcceptanceTest.java` (`ac9_edge_realHttpInvalidId`) | The percent-encoded cases (`AC%201`, `AC%C3%A91`, `AC%2F1`, `AC%5F1`) are most likely encoded a second time by `MockMvcRequestBuilders.get(String)` and the `TestRestTemplate` URI template handler (`%` → `%25`). The server then sees a literal `%` rather than a space, `é`, `/` or `_`. The tests still pass, but they show that `%` is rejected, not the characters named in the QA report. The `isIn(400, 404)` special case for `AC%2F1` is also a weak assertion. | The space and non-ASCII cases are claimed as covered over HTTP (qa-report "Additional edge cases") but probably are not. They are covered at unit level in `AccountIdTest`, so the risk is low. | Build these requests with `URI.create(...)` (MockMvc `get(URI)`, `TestRestTemplate.getForEntity(URI, ...)`) so the encoding is sent as written. Then assert the exact status. Owner: qa-engineer. |
| R-5 | minor | `ApplicationStartupAcceptanceTest.java` (`ac3_otherActuatorEndpointsDoNotExist`) | The `/actuator/health/*` sub-paths have no status assertion, and the 404 cases do not assert `application/problem+json`, although design §2 and §8 say "404 Problem Details". | The AC-3 outcome ("reports that it does not exist") is checked for the main paths. If health groups were enabled later, the sub-path check would not notice a 200. | Assert 404 (or non-2xx) for the health sub-paths, and the problem content type for the 404 cases. Owner: qa-engineer. |
| R-6 | minor | `ErrorHandlingAcceptanceTest.java` (`ac12_edge_otherMethods`) | `POST /accounts` is asserted with `isIn(404, 405)`. | A loose assertion hides which contract applies. Design §2 says the other paths are 404. | Assert the actual status (404) with the generic detail. Owner: qa-engineer. |
| R-7 | minor | `src/test/java/com/banking/app/api/ApiExceptionHandlerTest.java` (`shouldReturn400IdentifierDetail_whenMethodValidationFails`); `AccountResponseTest.java` (`shouldHaveExactlyOneComponent`) | The first test uses a fully-qualified `org.mockito.Mockito.mock(...)` inline instead of a static import. The second test name has no `_when<Condition>` part (conventions §5 / design §8 naming). Several tests declare `throws Exception` that is not needed. | Readability and consistency only. | Use a static import, rename the test (for example `shouldExposeOnlyIdentifier_whenInspected`) and drop the unneeded `throws`. |

### Severity definitions

- **blocker:** incorrect behaviour, data/money loss, security vulnerability, or ADR violation
- **major:** missing test for an AC/BR, broken convention with real impact, poor error handling
- **minor:** style, naming, readability. Does not block; the SE may defer it with a reason.

## Checked

- [x] Implements every AC in the story: AC-1 to AC-14 are each traced to at least one asserting acceptance test (`@DisplayName("AC-n: ...")`). Unit tests cover BR-2 (format, case sensitivity), BR-4 (service never calls `save`) and thread safety.
- [x] Conforms to the design and ADRs:
  - ADR-0005: domain port and `ConcurrentHashMap` implementation, which starts empty.
  - ADR-0003: Maven, versions pinned per design §10.
  - Design rules: no class-level `@Validated`, a shared `FORMAT` constant, fixed `detail` strings, the `application.properties` keys exactly as specified, no JaCoCo exclusions or thresholds, Spotless not bound to a phase.
  - Both documented deviations in `implementation-notes.md` (detail replaced after `super`, the 400 override returns directly) give the designed outcome.
- [x] Conventions (`docs/conventions.md`):
  - Records for the value object and DTO, constructor injection, `Optional` for lookups.
  - `domain` is framework-free.
  - Layering `api → application → domain ← infrastructure` holds.
  - RFC 7807 errors; boundary validation plus a domain invariant.
- [x] Money handling: not applicable. No monetary type or field exists, as the story requires.

## Resolved from previous iteration

| ID | Status |
|---|---|
| n/a (initial review) | |
