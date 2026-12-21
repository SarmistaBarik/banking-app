# Phase 5: Walking skeleton (scope and design proposal)

- **Status:** Proposed
- **Author:** Principal Engineer agent
- **Date:** 2026-12-21
- **Nature:** Roadmap-level planning input. This document is **not** a G1 story or a G2 design and approves nothing.
  It feeds the Product Owner (story) and the Principal Engineer (design) of the Phase 5 work item.

The goal is to prove the layers (`api → application → domain ← infrastructure`) and the full pipeline
(G1 to G6) on low-stakes work, before Phase 6 adds money logic.

## 1. Scope

### In scope

- A Spring Boot 3 / Java 17 / Maven project (`pom.xml`, Maven Wrapper) that starts and serves HTTP.
- One neutral read-only resource that crosses every layer: **account lookup by identifier, identity only**
  (no balance, no money, no creation). See §5 and Q2.
- `AccountRepository` interface (domain) plus a `ConcurrentHashMap` implementation (infrastructure), per ADR-0005.
- Health endpoint (Spring Boot Actuator, health only).
- RFC 7807 error handling for the skeleton's failure modes.
- Build tooling the gates need: Surefire (from the parent), JaCoCo report, Spotless with google-java-format.
- Unit tests (Software Engineer) and acceptance/integration tests (QA Engineer).

### Out of scope

- **Phase 6:** check balance (FEAT-001), deposit (FEAT-002), withdraw (FEAT-003); the `Money` value object;
  any balance field on `Account`; scale, rounding and currency rules; atomic balance updates.
- Account creation or provisioning (no POST endpoint, no seed data): this is a business question for Phase 6.
- Authentication and authorisation, CORS, TLS, rate limiting.
- Databases, containers, CI pipelines, any external infrastructure.
- Changes to `.claude/`, `scripts/`, `CLAUDE.md`, gates or `gates.conf`.

### Exit criteria for Phase 5

1. The work item is merged to `master` through a PR, with G1, G2 and G6 human-approved and G3, G4, G5 passed.
2. `./mvnw verify` is green on a clean clone. G3 and G4 pass with **unchanged** gate scripts.
3. Line coverage ≥ `COVERAGE_MIN_LINE` (80) as computed by G4, with no JaCoCo exclusions in `pom.xml`.
4. No Phase 6 business behaviour exists in `src/`.
5. Human end-of-phase review (roadmap §10).

## 2. Functional requirements (proposed input to the Product Owner's story)

| ID | Requirement |
|---|---|
| FR-1 | The application starts as a Spring Boot application (`./mvnw spring-boot:run` or `java -jar`), port 8080 by default, overridable by `server.port`. |
| FR-2 | `GET /accounts/{id}` returns the identity of an existing account. |
| FR-3 | A service in `application` mediates every request; the controller never calls the repository directly. |
| FR-4 | `AccountRepository` (domain interface) offers `Optional<Account> findById(AccountId)` and `Account save(Account)`. |
| FR-5 | `InMemoryAccountRepository` (infrastructure) implements FR-4 with a `ConcurrentHashMap` and starts empty. |
| FR-6 | `GET /actuator/health` reports `UP` with no component details; no other actuator endpoint is exposed over HTTP. |
| FR-7 | Every error response is RFC 7807 `application/problem+json`: unknown account 404, unknown route 404, unsupported method 405, unexpected failure 500 with a generic detail. |
| FR-8 | An account identifier that violates the identifier format (Q7) is rejected with 400 Problem Details. |
| FR-9 | Unit tests cover domain, application and infrastructure classes (Software Engineer). |
| FR-10 | Integration tests start the full Spring context and exercise FR-1, FR-2, FR-6, FR-7, FR-8 over HTTP (QA Engineer). |

## 3. Non-functional requirements

| ID | Requirement |
|---|---|
| NFR-1 Build reproducibility | Maven Wrapper committed with a pinned Maven version and `distributionSha256Sum`. All plugin versions pinned (parent-managed or explicit). Gates call Maven with `-B -ntp` (`lib.sh`). |
| NFR-2 Java level | Compiled with `<java.version>17</java.version>` (→ `maven.compiler.release=17`). Must build and run on the installed JDK 25 toolchain as well as on JDK 17. |
| NFR-3 Startup | Context starts in under 10 s on a developer laptop (soft target, not gated). |
| NFR-4 Test speed | Full `./mvnw verify` under 60 s after dependencies are cached; at most two Spring contexts in the suite (context caching). |
| NFR-5 Coverage | Line coverage ≥ 80 % (G4 computes it from `target/site/jacoco/jacoco.csv`). No threshold or exclusion in `pom.xml`: the threshold lives only in `gates.conf`. |
| NFR-6 Formatting | Spotless + google-java-format **≥ 1.28.0**, `<lineEndings>UNIX</lineEndings>` (conventions §2, harness §5). `spotless:check` clean at G3. |
| NFR-7 Error format | All 4xx/5xx bodies are `ProblemDetail` (conventions §4). |
| NFR-8 No leakage | No stack traces, exception class names or internal messages in responses: `server.error.include-stacktrace=never`, `server.error.include-message=never`, generic 500 detail. Actuator `show-details: never`. |
| NFR-9 Thread safety | The in-memory store is safe for concurrent `save`/`findById` (`ConcurrentHashMap`, immutable `Account`). No read-modify-write exists yet; atomic updates arrive with Phase 6. |
| NFR-10 Logging | Default Spring Boot Logback (no extra dependency). INFO at startup; unexpected exceptions logged once at ERROR server-side with stack trace; 4xx not logged above DEBUG; no request bodies or identifiers logged at INFO. |

## 4. Proposed package structure

```
src/main/java/com/banking/app/
├── BankingApplication.java            # @SpringBootApplication, main()
├── domain/                            # pure Java, no Spring imports
│   ├── AccountId.java                 # record; validates format (invariant)
│   ├── Account.java                   # record (AccountId id); Phase 6 adds the balance
│   ├── AccountNotFoundException.java
│   └── AccountRepository.java         # interface (port)
├── application/
│   └── AccountQueryService.java       # @Service; getAccount(AccountId) → Account or AccountNotFoundException
├── infrastructure/
│   └── InMemoryAccountRepository.java # @Repository; ConcurrentHashMap<AccountId, Account>
└── api/
    ├── AccountController.java         # GET /accounts/{id}
    ├── AccountResponse.java           # record DTO {id}
    └── ApiExceptionHandler.java       # @RestControllerAdvice extends ResponseEntityExceptionHandler
src/main/resources/application.properties   # actuator exposure, error settings

src/test/java/com/banking/app/
├── domain/AccountIdTest.java, AccountTest.java                     # Software Engineer
├── application/AccountQueryServiceTest.java                        # Software Engineer
├── infrastructure/InMemoryAccountRepositoryTest.java               # Software Engineer (incl. concurrent save/find)
└── acceptance/                                                     # QA Engineer only (H1 guard)
    ├── ApplicationStartupAcceptanceTest.java
    ├── AccountLookupAcceptanceTest.java
    └── ErrorHandlingAcceptanceTest.java
```

**Where the repository lives, and why.** The interface sits in `domain` because the domain owns the port it needs
(ADR-0005, conventions §1); the `ConcurrentHashMap` implementation sits in `infrastructure` so a later H2/JPA swap touches
only that package. Dependency direction stays `infrastructure → domain`. `application` may use Spring stereotypes
(`@Service`); only `domain` must be framework-free.

## 5. REST and health contract

| Method and path | Success | Errors |
|---|---|---|
| `GET /accounts/{id}` | `200 application/json` `{"id":"ACC-1"}` | `400` invalid id · `404` unknown account |
| `GET /actuator/health` | `200` `{"status":"UP"}` (no `components`, no `details`) | `503` `{"status":"DOWN"}` (Actuator default) |
| any other path | | `404` Problem Details |
| unsupported method on a known path | | `405` Problem Details |
| unexpected exception | | `500` Problem Details, detail `"An unexpected error occurred."` |

Error body (Spring `ProblemDetail`, `Content-Type: application/problem+json`):

```json
{ "type": "about:blank", "title": "Not Found", "status": 404,
  "detail": "Account not found.", "instance": "/accounts/NOPE" }
```

The `detail` is a fixed string and never echoes raw input or exception messages.

**Why identity-only lookup does not pre-empt Phase 6.** It defines no amount, no balance, no money type, no
creation rule and no business error other than "not found". FEAT-001 will *extend* `Account` with a balance and add
`GET /accounts/{id}/balance` (or whatever its design chooses) without changing this endpoint's meaning.
It lays the ADR-0005 repository seam that all three Phase 6 features need anyway. Alternatives are in Q2.

## 6. Acceptance criteria (proposed input to the Product Owner's story)

The story must use `### AC-n:` headings (G1 and G4 parse them).

### AC-1: Application starts (FR-1)
- **Given** the packaged application with default configuration
- **When** the Spring context starts on a random port
- **Then** startup completes without error and the embedded server accepts HTTP requests

### AC-2: Health reports UP (FR-6)
- **Given** the application is running
- **When** a client sends `GET /actuator/health`
- **Then** the response is `200` with body `{"status":"UP"}` and contains no component details

### AC-3: Only health is exposed (FR-6, NFR-8)
- **Given** the application is running
- **When** a client requests another actuator endpoint (e.g. `GET /actuator/env`)
- **Then** the response is `404`

### AC-4: Existing account is returned (FR-2, FR-3, FR-4, FR-5)
- **Given** an account with identifier `ACC-1` is stored in the repository
- **When** a client sends `GET /accounts/ACC-1`
- **Then** the response is `200 application/json` with body `{"id":"ACC-1"}`

### AC-5: Unknown account is reported as not found (FR-7)
- **Given** no account with identifier `NOPE` exists
- **When** a client sends `GET /accounts/NOPE`
- **Then** the response is `404 application/problem+json` with `status` 404 and no stack trace or exception name

### AC-6: Invalid identifier is rejected (FR-8)
- **Given** an identifier that violates the identifier format (e.g. 65 characters)
- **When** a client sends `GET /accounts/{that identifier}`
- **Then** the response is `400 application/problem+json`

### AC-7: Unknown route and wrong method use Problem Details (FR-7)
- **Given** the application is running
- **When** a client sends `GET /does-not-exist`, or `DELETE /accounts/ACC-1`
- **Then** the responses are `404` and `405` respectively, both `application/problem+json`

### AC-8: Unexpected failures do not leak internals (FR-7, NFR-8)
- **Given** the account service fails with an unexpected runtime exception
- **When** a client sends `GET /accounts/ACC-1`
- **Then** the response is `500 application/problem+json` with a generic detail and no stack trace, exception class or message

AC-8 is tested in a `@WebMvcTest` slice with the service replaced by a mock (`@MockitoBean`), so QA needs no hook in `src/main`.

## 7. Test strategy

| Level | Owner (conventions §5) | Location and naming | Covers |
|---|---|---|---|
| Unit | Software Engineer, TDD | `src/test/java/com/banking/app/<layer>/*Test.java`; methods `should<Behaviour>_when<Condition>()` | `AccountId` validation, `Account` equality, service found/not-found, repository save/find/empty and a concurrent save/find test (NFR-9) |
| Acceptance / integration | QA Engineer | `src/test/java/com/banking/app/acceptance/*AcceptanceTest.java`; `@DisplayName("AC-n: ...")` | AC-1 to AC-8 |

- **Integration style (Q9):** one `@SpringBootTest(webEnvironment = RANDOM_PORT)` class with `TestRestTemplate` for AC-1/AC-2/AC-3
  (proves a real server starts); `@SpringBootTest` + `@AutoConfigureMockMvc` for AC-4 to AC-7, seeding through the
  `AccountRepository` bean; `@WebMvcTest` for AC-8. The service unit test may use the real in-memory repository as a fake
  instead of Mockito; both are acceptable.
- **No Failsafe.** `*AcceptanceTest` matches Surefire's default `**/*Test.java` include, so every test runs in `test`.
  G4 counts acceptance cases from `target/surefire-reports` via the `.acceptance.` package in the class name.
- **G3** (`mvn test` + `spotless:check`): satisfied once `pom.xml` contains `spotless-maven-plugin`. At G3 time only unit
  tests exist; that is expected.
- **G4** (`mvn verify`, `jacoco.csv`, AC trace, QA PASS): `jacoco-maven-plugin` with `prepare-agent` and `report` bound to
  `verify`, producing CSV at the default path `target/site/jacoco/jacoco.csv`. **No** `check` goal and no exclusions in `pom.xml`.
  Spotless `check` is **not** bound to `verify`, so G4 failures stay about tests.
- **Coverage target:** ≥ 80 % lines (expected ~95 %; the only uncovered lines should be `BankingApplication.main`). See R1.

## 8. Dependencies and assumptions

Every row needs **human approval** (CLAUDE.md rule 6). Exact versions are fixed in the G2 design.

| Artifact | Scope | Why | Approval |
|---|---|---|---|
| `spring-boot-starter-parent` 3.5.x (latest patch) | parent | Dependency and plugin management; the stack the human chose | Needed (see Q5) |
| `spring-boot-starter-web` | compile | REST controller, embedded Tomcat, Jackson, `ProblemDetail` | Needed |
| `spring-boot-starter-validation` | compile | Bean Validation at the API boundary (conventions §4) | Needed (Q6) |
| `spring-boot-starter-actuator` | compile | Standard health endpoint without hand-written code | Needed (Q3) |
| `spring-boot-starter-test` | test | JUnit 5, AssertJ, Mockito, MockMvc, `TestRestTemplate` (conventions §5) | Needed |
| `spring-boot-maven-plugin` | build | Executable jar and `spring-boot:run` (FR-1) | Needed |
| `jacoco-maven-plugin` ≥ 0.8.14 | build | `jacoco.csv` for G4; version must support the JDK 25 runtime | Needed |
| `spotless-maven-plugin` (recent) + google-java-format ≥ 1.28.0 | build | G3 format check, H3 `format-java` hook; gjf < 1.28 crashes on JDK 25 | Needed |
| Maven Wrapper (`mvnw`, `mvnw.cmd`, `.mvn/wrapper/maven-wrapper.properties`, `only-script` type, no jar) | build | ADR-0003 requires a committed wrapper; `lib.sh` prefers `bash mvnw` | Needed (Q4) |

Surefire and the compiler plugin come from the parent; no Failsafe, Lombok, logging or JSON libraries are added.

**Assumptions.** A1: JDK 25 is the local toolchain (harness §5); bytecode targets 17. A2: Node.js and Git Bash are on
PATH (harness prerequisites). A3: Maven Central is reachable for the first build. A4: `.gitattributes` already gives
`mvnw` LF and `mvnw.cmd` CRLF, so no change is needed there. A5: the in-memory store being empty in production is acceptable
for the skeleton (R4).

## 9. Flow through the pipeline

**Recommendation (Q1): run the skeleton as `FEAT-000`, slug `walking-skeleton`, on branch `feature/FEAT-000-walking-skeleton`.**
`state.js` accepts it (`^(FEAT|DRYRUN)-\d{3}$`), `next-id` still returns `FEAT-001` afterwards (max 0 + 1), so FEAT-001 stays
Balance, and the branch matches the `feature/` convention. The orchestrator uses the ID the human gives in the `/feature new`
instruction (SKILL.md Start step 2 allows a planned ID). No harness change.

**Prerequisite (Q4):** the Maven Wrapper is merged to `master` first by the human through a `chore/maven-wrapper` PR, because
`mvnw` and `.mvn/**` are outside the Software Engineer's H1 lane (`guard-files.sh` allows `src/main/*`, `src/test/*`, `pom.xml` only).

| Stage | Agent | Produces | Human decides |
|---|---|---|---|
| Requirements → G1 ◆ | Product Owner | `work/FEAT-000-walking-skeleton/story.md` from §2 and §6, with ≥ 1 `BR-n` row (Q8) | The story: scope, ACs, the neutral slice (Q2), the identifier format (Q7) |
| Design → G2 ◆ | Principal Engineer | `design.md` with all `g2-design.sh` sections, exact dependency versions, task breakdown; ADRs only if Q5 needs one | The design and **every dependency in §8** |
| Implementation → G3 ⚙ | Software Engineer | `pom.xml`, `src/main/**`, unit tests, `implementation-notes.md` | Nothing (automated; fix loops ≤ 3) |
| Acceptance → G4 ⚙ | QA Engineer | `src/test/**/acceptance/**`, `qa-report.md` | Nothing (automated; routing per `stages.md`) |
| Review → G5 ⚙ | Code ∥ Security Reviewer | `review.md`, `security.md` | Nothing unless escalated |
| PR → G6 ◆ | Orchestrator, human | `pr-body.md`, PR into `master` | Approves the push, reviews and merges the PR |

Commits follow `stages.md`, e.g. `docs(FEAT-000): requirements (G1 approved)`, `feat(FEAT-000): implementation (G3 passed)`.

**ADRs and conventions.** No new ADR is strictly required: ADR-0003 and ADR-0005 already cover the build and the store.
Candidates for the human: (a) an ADR only if Q5 leads away from Spring Boot 3.x; (b) a one-line conventions §5 note that
acceptance tests run in Surefire (no Failsafe) and §1 note that `application` may use Spring stereotypes. Not created here.

## 10. Risks and open questions for the human

| # | Question or risk | Recommendation |
|---|---|---|
| Q1 | Work item identity: `FEAT-000` on `feature/FEAT-000-walking-skeleton`, versus a `chore/` branch outside `/feature` (loses the "built through the pipeline" proof), versus renumbering Phase 6 (breaks the backlog plan). | `FEAT-000`. |
| Q2 | Neutral slice across the layers. (a) identity-only `GET /accounts/{id}`; (b) a throwaway "ping" resource with its own repository, deleted in Phase 6; (c) health only (fails objectives 2 to 5); (d) seeded demo accounts (pre-empts provisioning rules). | (a): smallest slice that is not throwaway and adds no business rule. |
| Q3 | Health: Actuator versus a hand-written `/health` controller. | Actuator, health only, `show-details: never`: standard and less code to review. |
| Q4 | **Blocker for the pipeline as-is:** the SE cannot write `mvnw`/`.mvn/**` (H1). `mvn wrapper:wrapper` is technically allowed by the SE shell allowlist but would write outside the lane through a side channel and must not be used. Options: (a) human `chore/maven-wrapper` PR before FEAT-000; (b) human-approved harness change widening the SE lane; (c) no wrapper, gates fall back to `mvn` on PATH (contradicts ADR-0003). | (a). Also consider logging the side channel as a harness observation for Phase 8. |
| Q5 | Spring Boot line: 3.5.x is the last 3.x line; confirm it supports the JDK 25 runtime and check its open-source support status at implementation time. | Latest 3.5.x as instructed. If it is out of support, the human decides: accept for a kata, or adopt Boot 4 via a new ADR. |
| Q6 | `spring-boot-starter-validation` now or in Phase 6. | Now: conventions §4 require boundary validation, and FR-8 uses it. |
| Q7 | Identifier format: opaque string matching `^[A-Za-z0-9-]{1,64}$`. This is a product decision. | PO confirms or replaces it in the story; Phase 6 may tighten it. |
| Q8 | G1 requires at least one `BR-n` row. Skeleton rules are thin. | PO writes e.g. BR-1 "an unknown identifier is reported as not found", BR-2 the identifier format, BR-3 "the service reports its health". No harness change. |
| Q9 | Integration style: real port versus MockMvc only. | One `RANDOM_PORT` class for startup/health; MockMvc for the rest (§7). |
| Q10 | Security reviewers will notice there is no authentication. | Record "no authN/authZ" as out of scope in the story so G5 does not raise it as a blocker. |
| Q11 | `CLAUDE.md` says "Current phase: 4" and "No application code yet"; only the human may edit it. | Human updates it when Phase 5 starts. |
| R1 | Coverage: `BankingApplication.main` is not executed by tests. With a small codebase every uncovered line matters. | Expected ~95 %; if it is short, add tests, never exclusions in `pom.xml`. |
| R2 | JDK 25 runtime: Mockito's inline agent prints self-attach warnings; JaCoCo < 0.8.14 may fail to instrument. | Pin JaCoCo ≥ 0.8.14; if Mockito needs `-javaagent`, configure Surefire `argLine` as `@{argLine} ...` so JaCoCo's agent is kept. |
| R3 | `lib.sh` runs `bash mvnw`; a CRLF `mvnw` fails. | Covered by `.gitattributes` (A4); verify after the chore PR. |
| R4 | Reviewers may flag `save` as used only by tests, and an always-empty store in production. | Accept for the skeleton: Phase 6 deposit needs `save`; note it in the design. |
| R5 | Scope creep into Phase 6 during implementation (e.g. adding a balance field). | Exit criterion 4; reviewers check it against §1. |
