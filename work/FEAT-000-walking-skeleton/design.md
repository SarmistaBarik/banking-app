# FEAT-000 Design: Walking skeleton (account identity lookup and service health)

- **Author:** Principal Engineer agent
- **Status:** Approved (G2, 2026-12-21, by the human)
- **Implements:** `work/FEAT-000-walking-skeleton/story.md` (approved 2026-12-21)
- **Constrained by:** ADR-0003 (Maven + wrapper), ADR-0005 (in-memory persistence behind a domain `AccountRepository`), ADR-0010 (branch and PR flow)
- **Planning input:** `docs/architecture/phase-5-walking-skeleton.md` (human decisions of 2026-12-21 on its §10: Q3, Q5, Q6, Q9, §8, R1 to R5)

## 1. Summary

A Spring Boot 3.5.16 / Java 17 / Maven service with one read-only resource, `GET /accounts/{id}`, which crosses every layer
(`api → application → domain ← infrastructure`) and returns only the account identifier. The domain owns `AccountId`
(format and case-sensitive equality, BR-2), `Account` and the `AccountRepository` port. Infrastructure implements the port with an
empty `ConcurrentHashMap` (ADR-0005). Health comes from Actuator with only `health` exposed and no details (BR-3). Every error
is an RFC 7807 `ProblemDetail` with a fixed, generic `detail` (BR-5). There is no money, balance or account creation (story "Out of scope").
*Why this shape:* it is the smallest slice that is not throwaway: Phase 6 extends `Account` and reuses the repository seam, the error
handler and the build unchanged.

## 2. API contract

| Method | Path | Request body | Success | Errors |
|---|---|---|---|---|
| `GET` | `/accounts/{id}` | none | `200 application/json` `{"id":"<id>"}` | `400` invalid identifier · `404` account not found · `500` unexpected (Problem Details) |
| `GET` | `/actuator/health` | none | `200` `{"status":"UP"}` (no `components`, no `details`) | `503` `{"status":"DOWN"}` (Actuator default, not Problem Details) |
| any other method on `/accounts/{id}` (e.g. `DELETE`, `PUT`, `POST`) | | | | `405` Problem Details, `Allow: GET,HEAD,OPTIONS` header (Spring default) |
| `GET` | any other path, including `/actuator`, `/actuator/env`, `/actuator/info`, `/accounts`, `/accounts/` | | | `404` Problem Details |

Rules of the contract:

- `{id}` must match `^[A-Za-z0-9-]{1,64}$` (BR-2). It is compared **exactly** (case-sensitive); the server never trims, normalises
  or changes the case of it (BR-2, AC-14). `HEAD` and `OPTIONS` on `/accounts/{id}` behave as Spring MVC does by default.
- The success body has exactly one property, `id` (BR-4, AC-4, AC-5). No `balance`, `amount`, `currency` or any other field.
- Error bodies use `Content-Type: application/problem+json`. `type` is `about:blank`; `title` is the HTTP reason phrase; `status` is the
  code; `detail` is a **fixed string from section 5**, never the raw input or an exception message; `instance` is the request path
  (Spring default; it is the client's own input, not internal information). No other properties (no `trace`, `exception`, `errors`).

Example: existing account (AC-4)

```http
GET /accounts/ACC-1
```
```json
200 OK
Content-Type: application/json

{"id":"ACC-1"}
```

Example: unknown account (AC-7, AC-14)

```json
404 Not Found
Content-Type: application/problem+json

{"type":"about:blank","title":"Not Found","status":404,
 "detail":"The account was not found.","instance":"/accounts/NOPE"}
```

Example: invalid identifier (AC-8, AC-9)

```json
400 Bad Request
Content-Type: application/problem+json

{"type":"about:blank","title":"Bad Request","status":400,
 "detail":"The account identifier is invalid. It must be 1 to 64 letters, digits or hyphens.","instance":"/accounts/AC_1"}
```

Example: health (AC-2)

```json
200 OK
{"status":"UP"}
```

## 3. Domain model changes

All in `com.banking.app.domain`, pure Java (no Spring, web or persistence imports).

| Type | Shape | Invariants | Rule |
|---|---|---|---|
| `AccountId` | `record AccountId(String value)` with `public static final String FORMAT = "^[A-Za-z0-9-]{1,64}$";` | Compact constructor rejects `null` and any value not matching `FORMAT` by throwing `InvalidAccountIdException`. No trimming, no case folding. `equals`/`hashCode` are the record defaults (exact, case-sensitive `String` equality). `toString()` returns `value`. | BR-2, AC-8 to AC-11, AC-14 |
| `Account` | `record Account(AccountId id)` | `id` non-null (`Objects.requireNonNull`). Immutable. **No balance field** (added by FEAT-001). | BR-4 |
| `AccountRepository` | `interface`: `Optional<Account> findById(AccountId id)`; `Account save(Account account)` | `findById` never returns `null`, never returns an account with a different id. `save` stores by `account.id()` and returns the stored account. | BR-1, ADR-0005 |
| `InvalidAccountIdException` | `extends RuntimeException` | Fixed message `"Account identifier must be 1 to 64 letters, digits or hyphens."`; it does **not** include the rejected value (avoids log forging with untrusted input). | BR-2 |
| `AccountNotFoundException` | `extends RuntimeException`, constructor `(AccountId id)`, accessor `AccountId id()` | Fixed message `"Account not found."` The id is kept for server-side use only and is never copied into a response. | BR-1 |

*Why `FORMAT` is a constant on `AccountId`:* the API's Bean Validation annotation and the domain invariant use the same compile-time
constant, so the rule exists once (conventions §4 asks for both checks; this keeps them from drifting).
*Why ASCII `A-Z a-z`:* see section 12, risk S1 (story says "letters"; the approved planning input and Q2 meant ASCII letters).

## 4. Component changes by layer

Root package `com.banking.app`. Everything is new; there is no existing code.

| Layer | Class / file | Change |
|---|---|---|
| root | `BankingApplication` | `@SpringBootApplication` with `main`. Nothing else. |
| domain | `AccountId`, `Account`, `AccountRepository`, `InvalidAccountIdException`, `AccountNotFoundException` | New, as in section 3. |
| application | `AccountQueryService` | `@Service`, constructor-injected `AccountRepository`. One method: `Account getAccount(AccountId id)` returns the account or throws `AccountNotFoundException`. Read-only: never calls `save` (BR-4, AC-6). `application` may use Spring stereotypes; only `domain` is framework-free. |
| infrastructure | `InMemoryAccountRepository` | `@Repository implements AccountRepository`; `private final ConcurrentMap<AccountId, Account> accounts = new ConcurrentHashMap<>()`; starts **empty**; `findById` = `Optional.ofNullable(accounts.get(id))`; `save` = `accounts.put(account.id(), account)` then return `account`. No seed data. |
| api | `AccountController` | `@RestController @RequestMapping("/accounts")`. `@GetMapping("/{id}") AccountResponse getAccount(@PathVariable @Pattern(regexp = AccountId.FORMAT) String id)` → `AccountResponse.from(service.getAccount(new AccountId(id)))`. **Do not** annotate the class with `@Validated`: Spring Framework 6.2 built-in method validation then raises `HandlerMethodValidationException`, which the handler maps to 400. (With `@Validated` the AOP path throws `ConstraintViolationException` instead, which would fall into the 500 handler.) Calls only the service, never the repository. |
| api | `AccountResponse` | `record AccountResponse(String id)` with `static AccountResponse from(Account a)` returning `new AccountResponse(a.id().value())`. Exactly one field (BR-4). |
| api | `ApiExceptionHandler` | `@RestControllerAdvice extends ResponseEntityExceptionHandler`. Details in section 5. |
| config | `src/main/resources/application.properties` | See below. |
| build | `pom.xml` | Parent, dependencies and plugins from section 10. `<java.version>17</java.version>`. `groupId` `com.banking`, `artifactId` `banking-app`, packaging `jar`. |

`application.properties` (complete list; nothing else is needed):

```properties
spring.application.name=banking-app
# Actuator (BR-3, AC-2, AC-3): only health, over HTTP, without details or the discovery page
management.endpoints.access.default=none
management.endpoint.health.access=read-only
management.endpoints.web.exposure.include=health
management.endpoints.web.discovery.enabled=false
management.endpoint.health.show-details=never
management.endpoint.health.show-components=never
# Container-level error page fallback (BR-5): never include internals
server.error.include-stacktrace=never
server.error.include-message=never
server.error.include-binding-errors=never
server.error.include-exception=false
server.error.whitelabel.enabled=false
```

`server.port` stays at the default 8080 and remains overridable (AC-1 "default configuration").
`spring.mvc.problemdetails.enabled` is **not** set: Boot registers its own handler only when no `ResponseEntityExceptionHandler` bean
exists, and ours exists. Two competing handlers would be confusing.

## 5. Error handling

All responses below are `ProblemDetail`, `type` `about:blank`, `title` = reason phrase, `detail` = the fixed string shown.
Fixed strings live as constants in `ApiExceptionHandler`.

| Condition | Exception (source) | HTTP status | Problem `title` / fixed `detail` |
|---|---|---|---|
| Valid identifier, no such account (BR-1, AC-7, AC-14) | `AccountNotFoundException` (domain) | 404 | `Not Found` / `The account was not found.` |
| Identifier breaks the format (BR-2, AC-8, AC-9) | `HandlerMethodValidationException` (Spring, from `@Pattern`); override `handleHandlerMethodValidationException` | 400 | `Bad Request` / `The account identifier is invalid. It must be 1 to 64 letters, digits or hyphens.` |
| Same, if the domain check is reached directly (defence in depth) | `InvalidAccountIdException` (domain) | 400 | same as the row above |
| Unknown path, including non-exposed actuator endpoints (AC-3, AC-12) | `NoResourceFoundException` / `NoHandlerFoundException` (Spring) | 404 | `Not Found` / `The requested resource does not exist.` |
| Unsupported method on a known path, e.g. `DELETE /accounts/ACC-1` (AC-12) | `HttpRequestMethodNotSupportedException` (Spring) | 405 | `Method Not Allowed` / `The requested action is not supported for this resource.` |
| Any other Spring MVC exception handled by the base class (406, 415, other 400s) | various | as Spring decides | reason phrase / `The request could not be processed.` |
| Anything else (BR-5, AC-13) | any `Exception` | 500 | `Internal Server Error` / `An unexpected error occurred.` |

Implementation rules for `ApiExceptionHandler`:

1. `@ExceptionHandler(AccountNotFoundException.class)`, `@ExceptionHandler(InvalidAccountIdException.class)` and
   `@ExceptionHandler(Exception.class)` build `ProblemDetail.forStatusAndDetail(status, FIXED_DETAIL)`.
   Spring picks the most specific handler, so the base class's handlers still win for framework exceptions.
2. Override `handleExceptionInternal(...)`: when the body is a `ProblemDetail`, replace its `detail` with the fixed string for that
   status (404, 405, otherwise the generic 4xx text). This removes Spring's default details such as `No static resource ...` or
   `Method 'DELETE' is not supported.`, which name internals or echo input (BR-5). Remove nothing else Spring sets except `properties`.
3. Override `handleHandlerMethodValidationException(...)` to return the 400 identifier detail.
4. The 500 handler logs the exception **once at ERROR with the stack trace** server-side; nothing from the exception reaches the body.
   4xx outcomes are not logged above DEBUG. No identifier is logged at INFO (NFR-10 of the planning input).
5. Never build a `detail` by concatenating input or `ex.getMessage()`.

Errors rejected by Tomcat before Spring MVC (for example a malformed request line or an encoded `/` in the path) go to Boot's `/error`
fallback, which, with the properties in section 4, returns a minimal JSON body without message, trace or exception. That body is not
Problem Details; see section 12, risk T4.

## 6. Concurrency and consistency

- The feature is read-only over HTTP; there is no read-modify-write anywhere (BR-4, AC-6).
- `InMemoryAccountRepository` uses `ConcurrentHashMap`, so concurrent `findById` and `save` are safe and a reader never sees a
  partially stored account. `Account` and `AccountId` are immutable records, so they are safe to share between threads.
- Equality of `AccountId` is exact string equality, so two requests for `ACC-1` and `acc-1` can never resolve to the same map entry (AC-14).
- Atomic per-account balance updates (ADR-0005 constraint) do not apply yet: there is no balance. FEAT-002/003 must design them.
- A concurrent unit test (many threads saving distinct accounts and reading them back) proves the store is thread-safe (conventions §5).

## 7. Security considerations

- **Input validation (BR-2):** the path variable is validated at the boundary with `@Pattern(AccountId.FORMAT)` and again by the
  `AccountId` invariant. The regex has a fixed bound (`{1,64}`) and no nested quantifiers, so it cannot be abused for ReDoS.
  Spring 6 does no suffix matching and no trailing-slash matching, so `ACC.1` is invalid (400) and `/accounts/ACC-1/` is 404.
- **Information disclosure (BR-3, BR-5):** fixed `detail` strings; `server.error.include-*` never; whitelabel off; Actuator exposes only
  `health` with `show-details=never` and `show-components=never`; the `/actuator` discovery page is off; every other endpoint is
  `access=none`, so they are neither exposed nor callable. No `Server` header changes are made (Tomcat does not send a version by default).
- **Reflected input:** `instance` contains the request path. It is JSON-encoded in an `application/problem+json` body, so it is not an
  HTML injection vector. It contains only what the client sent.
- **Log injection:** exception messages never contain the raw identifier; the 400 path never logs the input above DEBUG.
- **Enumeration:** without authentication (story, Q4: out of scope), any client can probe identifiers and tell "exists" from "not found".
  That is inherent to BR-1 and accepted for this item. Phase 6 or a later security feature must revisit it.
- **Abuse:** no request body is accepted, so there is no payload-size attack surface beyond Tomcat defaults. Rate limiting is out of scope (story).
- **Supply chain:** all versions pinned (section 10); Maven Wrapper pinned with `distributionSha256Sum` (already on `master`).
- **Accepted risk, Spring Boot 3.5.16 end of life:** see section 12, risk T1. Recorded so the Security Reviewer sees it was decided by the human.

## 8. Test strategy

**Levels and owners** (conventions §5):

| Level | Owner | Location / naming | Spring context |
|---|---|---|---|
| Unit | Software Engineer, TDD | `src/test/java/com/banking/app/<layer>/*Test.java`; methods `should<Behaviour>_when<Condition>()` | none (plain JUnit 5, AssertJ, Mockito) |
| Acceptance, real port | QA Engineer | `acceptance/ApplicationStartupAcceptanceTest` | `@SpringBootTest(webEnvironment = RANDOM_PORT)` + `@AutoConfigureMockMvc`, `TestRestTemplate` for real HTTP |
| Acceptance, MockMvc | QA Engineer | `acceptance/AccountLookupAcceptanceTest`, `acceptance/ErrorHandlingAcceptanceTest` | the **same** annotations as above (so the context is cached and shared), `MockMvc` for requests |
| Acceptance, web slice | QA Engineer | `acceptance/UnexpectedFailureAcceptanceTest` | `@WebMvcTest(AccountController.class)` with `@MockitoBean AccountQueryService` |

This keeps the suite to **two** Spring contexts (planning NFR-4) while honouring the human's Q9 decision: one real-port class for
startup and health, MockMvc for the rest, a slice for the unexpected-failure AC. Every acceptance method carries
`@DisplayName("AC-n: ...")`; classes are named `*AcceptanceTest` and live in package `com.banking.app.acceptance` (G4 counts them by that package).

**Seeding.** Production starts with no accounts (story "Out of scope"). Acceptance tests seed through the `AccountRepository` bean
(`save`). Because the context is shared, seeded ids must be fixed and idempotent (`ACC-1`, the 64-character id, `7`), and tests must
never seed `NOPE` or `acc-1`.

**AC traceability:**

| AC / BR | Test level | Notes |
|---|---|---|
| AC-1 (start, accept requests) | Acceptance, real port | Context starts; a real HTTP `GET /actuator/health` over `TestRestTemplate` returns a response. Random port stands in for the default 8080; no other configuration is overridden. |
| AC-2 (health UP, no details; BR-3) | Acceptance, real port | Status 200; body JSON-equal (strict) to `{"status":"UP"}`, so `components`/`details` are absent. |
| AC-3 (no other operational info; BR-3) | Acceptance, real port | `GET /actuator/env`, `/actuator/info`, `/actuator/beans`, `/actuator` each return 404 Problem Details; bodies contain no property names or values. |
| AC-4 (existing account returned; BR-4) | Acceptance, MockMvc; unit (service, controller, `AccountResponse`) | Seed `ACC-1`; `GET /accounts/ACC-1` → 200, `application/json`, body JSON-equal (strict) to `{"id":"ACC-1"}`. |
| AC-5 (no monetary info; BR-4) | Acceptance, MockMvc | Same request; assert the body has exactly one field and contains none of `balance`, `amount`, `currency`. |
| AC-6 (lookup changes nothing; BR-4) | Acceptance, MockMvc; unit (service never calls `save`) | Two or more lookups give identical bodies; `repository.findById(ACC-1)` afterwards equals the seeded account. Unit: `verify(repository, never()).save(any())` or a fake that counts writes. |
| AC-7 (unknown → not found; BR-1) | Acceptance, MockMvc; unit (service throws `AccountNotFoundException`) | `GET /accounts/NOPE` → 404 `application/problem+json`, fixed detail; body has no `trace`, `exception`, class names. |
| AC-8 (65 chars rejected; BR-2) | Acceptance, MockMvc; unit (`AccountId`) | 65 letters → 400 Problem Details with the identifier detail, distinct from the 404 outcome. Unit: constructor throws `InvalidAccountIdException`. |
| AC-9 (disallowed char rejected; BR-2) | Acceptance, MockMvc; unit (`AccountId`, parameterised) | `AC_1` → 400 as above. Unit cases: `AC_1`, `AC 1`, `AC.1`, `é1`, empty string, `null`. |
| AC-10 (64 chars accepted; BR-2) | Acceptance, MockMvc; unit (`AccountId`) | Seed a 64-character id of letters, digits and hyphens; lookup returns it. |
| AC-11 (single char accepted; BR-2) | Acceptance, MockMvc; unit (`AccountId`) | Seed `7`; lookup returns `{"id":"7"}`. |
| AC-12 (unknown address / unsupported action; BR-5) | Acceptance, MockMvc | `GET /does-not-exist` → 404 with `The requested resource does not exist.`; `DELETE /accounts/ACC-1` → 405 with `The requested action is not supported for this resource.`; both `application/problem+json`, bodies without `static resource`, `Method 'DELETE'` or class names. |
| AC-13 (unexpected failure, no leak; BR-5) | Acceptance, web slice; unit (`ApiExceptionHandler`) | Mock service throws `new IllegalStateException("secret-internal-text com.banking.app.Internal")`; `GET /accounts/ACC-1` → 500 Problem Details with `An unexpected error occurred.`; body does not contain the message, `IllegalStateException`, `com.banking` or `at `. |
| AC-14 (case-sensitive; BR-2, BR-1) | Acceptance, MockMvc; unit (`AccountId` equality, repository) | Seed `ACC-1` only; `GET /accounts/acc-1` → 404 and body does not contain `ACC-1`. Unit: `new AccountId("acc-1")` not equal to `new AccountId("ACC-1")`; repository returns empty for `acc-1` when only `ACC-1` is stored. |
| Thread safety (ADR-0005, conventions §5) | Unit (`InMemoryAccountRepositoryTest`) | e.g. 8 threads × 500 distinct saves via `ExecutorService` + `CountDownLatch`, then every id is found. |

**Build and gates.** No Failsafe: `*AcceptanceTest` matches Surefire's default `**/*Test.java` include, so all tests run in the `test`
phase. G3 runs `test` + `spotless:check`. G4 runs `verify`; JaCoCo `prepare-agent` and `report` (bound to `verify`) produce
`target/site/jacoco/jacoco.csv`. No JaCoCo `check` goal and **no exclusions** in `pom.xml`; the 80 % threshold lives only in `gates.conf`.
Expected line coverage is above 90 %; the only line no test executes should be `SpringApplication.run` in `main`. If coverage is short,
add tests, never exclusions (R1, accepted by the human).

## 9. Task breakdown (for Software Engineer)

Each step: write the failing test first, make it pass with minimal code, refactor, then `bash mvnw -B -ntp test` stays green.
Format with Spotless (the `format-java` hook does it on save).

1. [ ] **Build skeleton.** Create `pom.xml` exactly per section 10 (parent 3.5.16, four starters, `spring-boot-maven-plugin`,
   `jacoco-maven-plugin` 0.8.14 with `prepare-agent` and `report`@`verify`, `spotless-maven-plugin` 2.46.1 with google-java-format 1.28.0
   and `<lineEndings>UNIX</lineEndings>`, Spotless `check` **not** bound to any phase). Add `BankingApplication` and
   `application.properties` (section 4). Check: `bash mvnw -B -ntp verify` succeeds and `target/site/jacoco/jacoco.csv` exists;
   `bash mvnw -B -ntp spotless:check` is clean.
2. [ ] **`AccountId`.** Tests first: accepts `7`, `ACC-1`, a 64-character id; rejects `null`, empty, 65 characters, `AC_1`, `AC 1`,
   `AC.1`, `é1` with `InvalidAccountIdException` whose message does not contain the input; `ACC-1` ≠ `acc-1`; equal values are
   equal with equal hash codes. Then implement (`FORMAT` constant, compact constructor).
3. [ ] **`Account`.** Tests: rejects `null` id; two accounts with equal ids are equal. Implement the record (no balance).
4. [ ] **Domain exceptions and port.** Add `AccountNotFoundException` (test: keeps the id, message is `Account not found.`) and the
   `AccountRepository` interface.
5. [ ] **`InMemoryAccountRepository`.** Tests: empty on creation (`findById` empty); `save` then `findById` returns it; `save` returns
   the account; case-sensitive lookup (`acc-1` empty when `ACC-1` stored); concurrent save/find test (section 8). Implement.
6. [ ] **`AccountQueryService`.** Tests (Mockito mock or the in-memory repository as a fake): returns the account when present; throws
   `AccountNotFoundException` carrying the id when absent; never calls `save`. Implement.
7. [ ] **`AccountResponse`.** Test: `from(account)` gives the identifier and the record has exactly one component. Implement.
8. [ ] **`AccountController`.** Plain unit test with a mocked service: delegates and maps to `AccountResponse`. Implement with
   `@PathVariable @Pattern(regexp = AccountId.FORMAT)` and **no** class-level `@Validated`.
9. [ ] **`ApiExceptionHandler`.** Plain unit tests (instantiate the handler, pass exceptions and a `ServletWebRequest` over a
   `MockHttpServletRequest`): not-found → 404 fixed detail; `InvalidAccountIdException` → 400 fixed detail; generic exception → 500
   fixed detail and the exception message is absent; `handleExceptionInternal` replaces the detail for 404/405/other 4xx. Implement per section 5.
10. [ ] **Verify and hand over.** `bash mvnw -B -ntp verify` green, `spotless:check` clean, no Phase 6 code (no `Money`, no balance,
    no create endpoint), no JaCoCo exclusions. Write `work/FEAT-000-walking-skeleton/implementation-notes.md`, noting any deviation.

Not for the Software Engineer: classes under `src/test/java/com/banking/app/acceptance/**` (QA Engineer, section 8).

## 10. New dependencies

All of these **require human approval at G2** (CLAUDE.md rule 6). Nothing beyond planning input §8 is added. Versions shown as
"managed" are fixed by the `spring-boot-starter-parent` 3.5.16 BOM, so the pom declares no version for them; that keeps the stack consistent.

| Artifact | Version | Scope | Justification |
|---|---|---|---|
| `org.springframework.boot:spring-boot-starter-parent` | **3.5.16** (pinned) | parent | Dependency and plugin management for the chosen stack; last 3.5.x (human decision Q5; EOL accepted, risk T1). |
| `org.springframework.boot:spring-boot-starter-web` | 3.5.16 (managed) | compile | REST controller, embedded Tomcat, Jackson and `ProblemDetail` support. |
| `org.springframework.boot:spring-boot-starter-validation` | 3.5.16 (managed) | compile | Bean Validation (`@Pattern`) at the API boundary, required by conventions §4 (human decision Q6). |
| `org.springframework.boot:spring-boot-starter-actuator` | 3.5.16 (managed) | compile | Standard health endpoint without hand-written code (human decision Q3). |
| `org.springframework.boot:spring-boot-starter-test` | 3.5.16 (managed) | test | JUnit 5, AssertJ, Mockito, MockMvc, `TestRestTemplate`, `@MockitoBean` (conventions §5). |
| `org.springframework.boot:spring-boot-maven-plugin` | 3.5.16 (managed) | build | Executable jar and `spring-boot:run`. |
| `org.jacoco:jacoco-maven-plugin` | **0.8.14** (explicit, overrides the parent-managed version) | build | Produces `jacoco.csv` for G4; 0.8.14 is the first release that instruments classes on the JDK 25 runtime (R2). |
| `com.diffplug.spotless:spotless-maven-plugin` | **2.46.1** (explicit) | build | Formatting check for G3 and the `format-java` hook. |
| `com.google.googlejavaformat:google-java-format` (run by Spotless, not on the classpath) | **1.28.0** | build tool | Formatter; earlier versions crash on JDK 25 (conventions §2). |

Already on `master`, not new: Maven Wrapper 3.3.4 (`only-script`) running Maven 3.10.3 with a pinned SHA-256 (ADR-0003).
Surefire and the compiler plugin come from the parent. Not added: Failsafe, Lombok, extra logging or JSON libraries,
`maven-dependency-plugin` Mockito agent wiring (only if JDK 25 makes Mockito fail rather than warn; that would be a design change, R2).

## 11. New ADRs

None. ADR-0003 and ADR-0005 already cover the build and the store. Staying on Spring Boot 3.x needs no ADR, and the human decided its
end-of-life is recorded as an accepted risk here rather than in an ADR (section 12, T1).

## 12. Risks and alternatives considered

**Story issues (for the human; the BRs and ACs are not changed by this design):**

| # | Issue | How the design handles it |
|---|---|---|
| S1 | BR-2 says "letters" without saying which. Read literally, `é` or `Ж` are letters. The approved Q2 recommendation and the planning input Q7 used `^[A-Za-z0-9-]{1,64}$`. | Design uses ASCII letters only, and treats `é1` as invalid. If the human means Unicode letters, the Product Owner must amend BR-2 and the design changes the constant. **Please confirm at G2.** |
| S2 | No AC covers an empty identifier. `GET /accounts/` matches no route. | Returns 404 "resource does not exist", not 400. Consistent with BR-2 (an empty identifier is never looked up). Noted for QA, no AC needed. |

**Technical risks:**

| # | Risk | Decision / mitigation |
|---|---|---|
| T1 | **Spring Boot 3.5.16 is past open-source support** (3.5.x OSS support ended 2026-06-30). New CVEs in Boot, Spring Framework 6.2 or managed libraries may get no public fix. | **Accepted by the human on 2026-12-21** (planning Q5, verbatim "approved"): pin 3.5.16, no Boot 4, no ADR. Acceptable for a kata with no real data. The Security Reviewer should note it, not block on it. Revisit (Boot 4 via a new ADR) before any real use. |
| T2 | JDK 25 runtime with Java 17 bytecode: Mockito's inline agent prints dynamic-attach warnings; older JaCoCo fails to instrument. | JaCoCo 0.8.14. Warnings are tolerated. If an `argLine` is ever added it must start with `@{argLine}` to keep JaCoCo's agent. |
| T3 | `spotless-maven-plugin` 2.46.1 was chosen from knowledge at design time. If it fails to resolve or to run gjf 1.28.0 on JDK 25 at G3. | The Software Engineer reports it in implementation notes and the orchestrator routes it back here; no silent version bump. |
| T4 | Requests rejected by Tomcat before Spring MVC get Boot's `/error` JSON, not Problem Details. | Stripped of message, trace and exception by properties (BR-5 still holds). Not covered by an AC; acceptable for the skeleton. |
| T5 | Reviewers may flag `AccountRepository.save` as used only by tests, and an always-empty production store (planning R4). | Accepted: the story puts provisioning out of scope, and Phase 6 needs `save`. |
| T6 | The `InvalidAccountIdException` handler is not reachable over HTTP while Bean Validation runs first. | Kept as defence in depth and covered by the handler unit test (task 9), so it does not cost coverage. |
| T7 | Shared cached context: seeded accounts persist across acceptance classes. | Fixed, idempotent seeds; never seed `NOPE` or `acc-1` (section 8). |
| T8 | Scope creep into Phase 6 (planning R5). | Task 10 checks it; reviewers check against the story "Out of scope". |

**Alternatives considered:**

- *Hand-written `/health` controller* instead of Actuator: less to configure, but more code to review. The human chose Actuator (Q3).
- *Validate only in the domain* (no Bean Validation): one fewer dependency, but conventions §4 require boundary validation. The shared
  `FORMAT` constant removes the duplication cost.
- *Custom problem `type` URIs* (e.g. `/problems/account-not-found`): more self-describing, but they add a contract to maintain. Status
  plus fixed `detail` already distinguishes "invalid" from "not found". Phase 6 business errors (e.g. insufficient funds) may justify them.
- *Three Spring contexts* (separate MockMvc context): simpler annotations, but slower. Sharing one `RANDOM_PORT` + MockMvc context keeps two.
- *`spring.web.resources.add-mappings=false`*: would turn unknown paths into `NoHandlerFoundException`; unnecessary because both
  exceptions get the same fixed 404 detail.
