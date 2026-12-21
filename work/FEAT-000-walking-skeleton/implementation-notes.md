# FEAT-000 Implementation notes

## Built
- `pom.xml` per design section 10 (Boot 3.5.16, JaCoCo 0.8.14, Spotless 2.46.1 + gjf 1.28.0, UNIX line endings, no exclusions or thresholds, Spotless not bound to a phase).
- Domain: `AccountId` (FORMAT constant), `Account`, `AccountRepository`, `InvalidAccountIdException`, `AccountNotFoundException`.
- `AccountQueryService`, `InMemoryAccountRepository` (empty, ConcurrentHashMap), `AccountController` (no `@Validated`), `AccountResponse`, `ApiExceptionHandler`, `application.properties`.
- Unit tests for every class (37 tests), including the concurrent repository test.

## Build
- `./mvnw -B -ntp verify`: BUILD SUCCESS, `target/jacoco.exec` and report produced; `spotless:check` clean. JDK 25: all pinned versions resolved and ran; only Mockito dynamic-attach warnings.

## Deviations (none against the contract)
- `ApiExceptionHandler.handleExceptionInternal` calls `super` first and then replaces the `detail` of the resulting body. Spring passes a `null` body for most framework exceptions and builds the ProblemDetail inside `super`, so replacing before the call (design 5, rule 2 wording) would not take effect. Same outcome as designed.
- The validation override (400) returns the entity directly rather than via `handleExceptionInternal`, so the identifier detail is kept.
- Handler unit tests call framework-exception cases through the public `handleException(ex, request)`.
- Mockito stack-trace output appears in the test log from the 500 handler test (expected: it logs at ERROR).

## Not verified here
- Real HTTP behaviour (400 via `@Pattern` and `HandlerMethodValidationException`, `/actuator` 404 bodies, 405 `Allow` header) is only covered by QA acceptance tests, not yet written.

## Findings resolved
n/a

## Design issues
none
