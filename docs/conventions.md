# Engineering Conventions

Standards every agent follows. Owner: **Principal Engineer**. These are *defaults*: an accepted ADR
overrides a convention, and changing a convention needs human approval.

## 1. Code structure

Package root: `com.banking.app`. Layered and dependency-inverted (hexagonal-lite):

```
com.banking.app
├── domain/          # Account, Money, domain exceptions, AccountRepository (interface)
│                    #   — pure Java: NO Spring, NO web, NO persistence imports
├── application/     # Use cases / services orchestrating the domain (DepositService, …)
├── infrastructure/  # AccountRepository implementations (in-memory per ADR-0005)
└── api/             # REST controllers, request/response DTOs, exception → HTTP mapping
```

**Dependency rule:** `api → application → domain ← infrastructure`. Domain depends on nothing.
*Why:* business rules stay testable without Spring, and swapping persistence (ADR-0005) touches only `infrastructure`.

## 2. Java

- Java 17 features welcome: `record` for DTOs and value objects, `sealed` types where useful, `var` for obvious local types only.
- Immutability by default: `final` fields, no setters on domain objects unless justified.
- Constructor injection only (no field `@Autowired`).
- No `null` returns from public methods; use `Optional` for "may be absent" lookups.
- Formatting: Spotless + google-java-format, applied by the `format-java` hook and checked at G3 (configured in Phase 5).
  On the JDK 25 toolchain, pin google-java-format **≥ 1.28.0** and set Spotless `<lineEndings>UNIX</lineEndings>`.

## 3. Money

- Type: `BigDecimal`, wrapped in a `Money` value object. **Never** `double`/`float`.
- Construct from `String` or `long`, never from `double` (`new BigDecimal(0.1)` is inexact).
- Compare with `compareTo`, not `equals` (`2.0` vs `2.00`).
- Scale, rounding and currency rules are **business rules**: defined by the Product Owner in
  `docs/requirements/business-rules.md`, then fixed in the design.

## 4. REST API

- JSON over HTTP, resource-oriented paths (e.g. `/accounts/{id}/deposits`). The exact contract is set in each design.
- Errors use RFC 7807 Problem Details (Spring's `ProblemDetail`). Never expose stack traces or internals.
- Validate all input at the API boundary (Bean Validation) **and** enforce invariants in the domain.

## 5. Testing

| Level | Tool | Owner | Location |
|---|---|---|---|
| Unit (domain, application) | JUnit 5, AssertJ, Mockito | Software Engineer | `src/test/java/.../` mirroring the main package |
| Web slice / integration | `@WebMvcTest` / `@SpringBootTest` + MockMvc | QA Engineer | `src/test/java/.../acceptance/` |

- **TDD:** the Software Engineer writes a failing test first, then the minimal code, then refactors.
- Test names describe behaviour: `shouldRejectWithdrawal_whenAmountExceedsBalance()`.
- Every acceptance criterion in a story has **at least one** acceptance test that references its ID
  (e.g. `@DisplayName("AC-2: ...")`).
- Coverage gate (G4): **≥ 80 % line coverage**, computed by the gate from JaCoCo `jacoco.csv` (threshold in `scripts/gates/gates.conf`).
- **Acceptance test classes must be named `*AcceptanceTest`** (or match the Surefire/Failsafe includes the design configures).
  Surefire silently skips classes like `*AT`, and G4 fails if no acceptance test actually ran.
- Concurrency-sensitive code (balance updates) needs a concurrent test.

## 6. Commits

Conventional Commits, one per completed stage, scoped by feature ID:

| Type | Use |
|---|---|
| `docs` | requirements, design, ADRs, reports |
| `test` | tests only |
| `feat` | new behaviour |
| `fix` | bug fix (including review findings) |
| `refactor` | no behaviour change |
| `chore` / `build` / `ci` | tooling, Maven, harness |

## 7. Documentation

- Markdown, LF line endings, one sentence per idea, tables over prose for structured info.
- Link to files by repo-relative path.
- Do not duplicate content: link to the source of truth instead.
