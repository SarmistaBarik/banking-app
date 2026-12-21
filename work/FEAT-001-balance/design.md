# FEAT-001 Design: Check balance

- **Author:** Principal Engineer agent
- **Status:** Approved (G2, 2026-12-21, by the human)
- **Implements:** `work/FEAT-001-balance/story.md` (approved 2026-12-21)
- **Constrained by:** ADR-0003 (Maven), ADR-0005 (in-memory persistence, atomic per-account update), ADR-0010 (branch and PR flow), ADR-0011 (Money and string amounts, **Proposed** with this design)
- **Builds on:** `work/FEAT-000-walking-skeleton/design.md` (approved). Sections marked "As FEAT-000 §n" are unchanged.

## 1. Summary

A new read-only resource `GET /accounts/{id}/balance` returns `{"accountId","amount","currency"}`, with the amount as a
2-decimal string in EUR (BR-9, ADR-0011). `GET /accounts/{id}` keeps returning only the identifier (BR-4 is unchanged).
The domain gains a `Money` value object (BigDecimal, scale exactly 2, non-negative, never rounds) and `Account` gains a balance.
The in-memory store starts with the three sample accounts (BR-11) and gets an atomic `update(id, change)` operation, built on
`ConcurrentHashMap.computeIfPresent`, that FEAT-002/003 must use for read-modify-write (FEAT-000 S-5). The carried-forward FEAT-000
minors are fixed in the error handler and the tests.
*Why a sub-resource instead of adding `balance` to `GET /accounts/{id}`:* BR-4 says the account lookup returns only the identifier,
and the FEAT-000 tests assert that. A separate resource leaves that contract intact and keeps the balance in one place.

## 2. API contract

| Method | Path | Request body | Success | Errors |
|---|---|---|---|---|
| `GET` | `/accounts/{id}/balance` | none | `200 application/json` `{"accountId":"<id>","amount":"<d+.dd>","currency":"EUR"}`, header `Cache-Control: no-store` | `400` invalid identifier · `404` account not found · `500` unexpected (Problem Details) |
| any other method on `/accounts/{id}/balance` | | | | `405` Problem Details (as FEAT-000 §2) |
| `GET` | `/accounts/{id}` | none | unchanged: `200 {"id":"<id>"}` | as FEAT-000 §2 |
| `GET` | `/actuator/health`, other paths | | as FEAT-000 §2 | as FEAT-000 §2 |

Rules of the contract:

- `{id}`: as FEAT-000 §2 (`^[A-Za-z0-9-]{1,64}$`, exact and case-sensitive, never normalised).
- The success body has **exactly three** properties. `accountId` is the requested identifier (BR-6, AC-4). `amount` is a JSON
  **string**, `balance.amount().toPlainString()`, always with 2 decimals (`"0.00"`, `"250.50"`), never scientific notation (BR-9, ADR-0011).
  `currency` is always `"EUR"` (BR-9). No other property, no data about any other account (AC-4).
- `Cache-Control: no-store`: a balance is personal financial data, so intermediaries and browsers must not cache it (section 7).
- Error bodies: as FEAT-000 §2 and section 5. An error body never contains `amount` or `currency` (AC-7 to AC-12 "states no balance").
- `HEAD` and `OPTIONS` behave as Spring MVC does by default.

Example: existing account (AC-1, AC-2)

```http
GET /accounts/ACC-1/balance
```
```json
200 OK
Content-Type: application/json
Cache-Control: no-store

{"accountId":"ACC-1","amount":"100.00","currency":"EUR"}
```

Example: zero balance (AC-3)

```json
200 OK
{"accountId":"ACC-0","amount":"0.00","currency":"EUR"}
```

Example: unknown account (AC-7, AC-8, AC-11)

```json
404 Not Found
Content-Type: application/problem+json

{"type":"about:blank","title":"Not Found","status":404,
 "detail":"The account was not found.","instance":"/accounts/NOPE/balance"}
```

Example: invalid identifier (AC-9, AC-10): `400`, detail `The account identifier is invalid. It must be 1 to 64 letters, digits or hyphens.`

## 3. Domain model changes

All in `com.banking.app.domain`, pure Java. `AccountId`, `AccountNotFoundException`, `InvalidAccountIdException`: as FEAT-000 §3.

| Type | Shape | Invariants / behaviour | Rule |
|---|---|---|---|
| `Money` (new) | `record Money(BigDecimal amount)`; `public static final String CURRENCY = "EUR"`; `static Money of(String)`; `static Money zero()`; `Money plus(Money)`; `Money minus(Money)`; `String currency()` returns `CURRENCY` | Compact constructor: `null` → `InvalidAmountException`; `amount.signum() < 0` → `InvalidAmountException`; `amount.scale() > 2` → `InvalidAmountException` (**never rounds**); otherwise stores `amount.setScale(2, RoundingMode.UNNECESSARY)`. So every instance has scale 2 and record `equals`/`hashCode` equal numeric equality (`of("2.0").equals(of("2.00"))`). `of(String)`: `null` or unparsable (`NumberFormatException`) → `InvalidAmountException`. `plus`/`minus`: exact `BigDecimal.add`/`subtract`, result goes through the constructor, so a negative result is rejected. No `double` anywhere. | BR-9, BR-10, BR-13 (defence in depth), ADR-0011 |
| `InvalidAmountException` (new) | `extends RuntimeException` | Fixed message `"Amount must be zero or positive with at most 2 decimal places."`; never contains the rejected value (log forging, as `InvalidAccountIdException`). Not mapped to HTTP in FEAT-001: nothing a client sends reaches it, so if it ever occurs it is a programming error and the generic 500 is correct. FEAT-002 maps it. | BR-10 |
| `Account` (changed) | `record Account(AccountId id, Money balance)`; extra constructor `Account(AccountId id)` = `this(id, Money.zero())`; `Account withBalance(Money newBalance)` | Both components non-null (`Objects.requireNonNull`). Immutable; `withBalance` returns a new instance with the same id. No `deposit`/`withdraw` methods (FEAT-002/003 add them). The one-argument constructor means "account with a zero balance"; it also keeps the FEAT-000 acceptance tests compiling, which the Software Engineer may not edit (see section 12, T2). | BR-6, BR-7 |
| `AccountRepository` (changed) | `Optional<Account> findById(AccountId id)` (unchanged); `Account save(Account account)` (unchanged behaviour); **new** `Optional<Account> update(AccountId id, UnaryOperator<Account> change)` | `update` contract, written as Javadoc on the port: (1) **atomic per account**: `change` receives the current account and its result is stored, with no other update of that account in between; (2) returns the stored result, or `Optional.empty()` and does not call `change` when the account does not exist; (3) if `change` throws, nothing is stored and the exception propagates (BR-8 for FEAT-002/003); (4) `change` must return a non-null account with the same id, else `IllegalStateException` and nothing is stored; (5) `change` must be fast, side-effect-free and must not call the repository. `save` Javadoc: "insert or replace; **never** use it for read-modify-write of an existing account, use `update`" (S-5). | BR-7, BR-8, ADR-0005 |

`Account` has no transaction history: the balance is the net of accepted operations because the only way to change it is a
`withBalance` applied through `update` (BR-7). FEAT-002/003 add the operations.

## 4. Component changes by layer

| Layer | Class / file | Change |
|---|---|---|
| domain | `Money`, `InvalidAmountException` | New, section 3. |
| domain | `Account`, `AccountRepository` | Changed, section 3. |
| application | `AccountQueryService` | **Unchanged.** The balance endpoint reuses `getAccount(AccountId)`; a separate `getBalance` would duplicate it. Still never calls `save` or `update` (BR-6). |
| infrastructure | `SampleAccounts` (new) | `final class`, package `infrastructure`, `static List<Account> all()` returning, in order, `ACC-0` `0.00`, `ACC-1` `100.00`, `ACC-2` `250.50` (story sample data, BR-11). Values built with `Money.of("...")`. |
| infrastructure | `InMemoryAccountRepository` (changed) | Two constructors: public **no-argument** constructor = `this(SampleAccounts.all())` (Spring uses it, because it is the default constructor and neither is `@Autowired`); public `InMemoryAccountRepository(Collection<Account> initial)` for unit tests, which stores each account and throws `IllegalArgumentException` on a duplicate id. `update` = `Optional.ofNullable(accounts.computeIfPresent(id, (key, current) -> checked(key, change.apply(current))))`, where `checked` throws `IllegalStateException` if the result is `null` or has another id (a `null` return from the remapping function would otherwise **delete** the account). `findById`, `save`: unchanged. |
| api | `AccountController` (changed) | New method `@GetMapping("/{id}/balance") ResponseEntity<BalanceResponse> getBalance(@PathVariable @Pattern(regexp = AccountId.FORMAT) String id)` → `ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(BalanceResponse.from(service.getAccount(new AccountId(id))))`. Still no class-level `@Validated` (FEAT-000 §4). `getAccount` unchanged. |
| api | `BalanceResponse` (new) | `record BalanceResponse(String accountId, String amount, String currency)`; `static BalanceResponse from(Account a)` = `new BalanceResponse(a.id().value(), a.balance().amount().toPlainString(), a.balance().currency())`. Exactly three components. |
| api | `ApiExceptionHandler` (changed) | Section 5, rules 6 to 8. |
| config | `application.properties` | Unchanged (FEAT-000 §4). |
| build | `pom.xml` | Unchanged. No new dependency. |

## 5. Error handling

All rows of FEAT-000 §5 apply unchanged, for `/accounts/{id}/balance` as for `/accounts/{id}`. Fixed detail strings are the same.

| Condition | Exception (source) | HTTP status | Problem `title` / fixed `detail` |
|---|---|---|---|
| Valid identifier, no such account (AC-7, AC-8, AC-11) | `AccountNotFoundException` | 404 | `Not Found` / `The account was not found.` |
| Identifier breaks the format (AC-9, AC-10) | `HandlerMethodValidationException` on parameter `id` | 400 | `Bad Request` / `The account identifier is invalid. It must be 1 to 64 letters, digits or hyphens.` |
| Method validation fails on any other parameter (none exist yet; FEAT-002 may add one) | `HandlerMethodValidationException` | 400 | `Bad Request` / `The request could not be processed.` (until a design defines a specific detail) |
| `DELETE`/`POST`/`PUT` on `/accounts/{id}/balance` | `HttpRequestMethodNotSupportedException` | 405 | `Method Not Allowed` / `The requested action is not supported for this resource.` |
| Framework-raised 5xx (e.g. `HttpMessageNotWritableException`, `MissingPathVariableException`) | base class → `handleExceptionInternal` | as Spring decides (5xx) | reason phrase / `An unexpected error occurred.` (500) or `The request could not be processed.` (other 5xx, e.g. 503) |
| Client disconnected while the response was written | client-abort I/O exception reaching `handleUnexpected` | none (no body can be delivered) | none |
| Anything else (AC-12) | any `Exception` | 500 | `Internal Server Error` / `An unexpected error occurred.` |

Rules 1 to 5 of FEAT-000 §5 stay. New rules for `ApiExceptionHandler` (fixing FEAT-000 R-1, R-2, R-3, S-3, S-4):

6. **`handleExceptionInternal`:** after `super`, when the body is a `ProblemDetail`: set the fixed detail **and**
   `problem.setProperties(null)` (R-2/S-4, rule 2 of FEAT-000 §5). When `statusCode.is5xxServerError()`, log `ex` once at ERROR
   with the stack trace, message `"Unexpected framework error while handling request"` (R-1/S-4). 4xx stay at DEBUG or below.
7. **`handleUnexpected`:** if `DisconnectedClientHelper.isClientDisconnectedException(ex)` (Spring Framework 6.1+,
   `org.springframework.web.util`, already on the classpath) log at DEBUG without a stack trace and `return null` (the response is
   gone; nothing to write). Otherwise unchanged: log once at ERROR with the stack trace, generic 500 (S-3).
8. **`handleHandlerMethodValidationException`:** return the identifier detail only when **every** entry of
   `ex.getParameterValidationResults()` has `getMethodParameter().getParameterName()` equal to `"id"`; otherwise the generic 400
   detail `The request could not be processed.` (R-3). Parameter names are available because `spring-boot-starter-parent` compiles
   with `-parameters`.

## 6. Concurrency and consistency

- The balance check is read-only: `findById` reads one immutable `Account` from the `ConcurrentHashMap`, so a reader always sees a
  complete account and balance, never a half-applied update (BR-6). Repeated reads return the same value until an `update` (AC-5).
- **Update seam for FEAT-002/003 (ADR-0005, FEAT-000 S-5):** `update` uses `ConcurrentHashMap.computeIfPresent`, which runs the
  remapping function atomically for that key: concurrent updates of one account are serialised, updates of different accounts do not
  block each other, and no update is lost. If the function throws, the mapping is unchanged (rule 3 of the `update` contract), which
  gives BR-8 for free. Because the function runs while a bin lock is held, it must be short and must not touch the repository
  (rule 5); Javadoc says so.
- `save` is an unconditional `put` (last write wins). It is kept for test fixtures and as the insert path; its Javadoc forbids
  read-modify-write with it. No production code calls `save` in FEAT-001.
- `Money` and `Account` are immutable records, safe to share across threads.
- **Concurrent test (conventions §5):** a unit test starts e.g. 8 threads × 500 `update(id, a -> a.withBalance(a.balance().plus(Money.of("0.01"))))`
  on one account starting at `0.00` (built with the collection constructor); the final balance is exactly `40.00`. A second
  variant mixes `findById` readers and asserts every read balance is a multiple of `0.01` between `0.00` and `40.00`
  (no torn reads). The FEAT-000 distinct-saves test stays.

## 7. Security considerations

As FEAT-000 §7, plus:

- **Authorisation (BR-12, FEAT-000 S-2):** any client can read any balance and can enumerate identifiers (200/404). This is now
  real disclosure of financial data, accepted by the human as a known limitation (story Q4). No mitigation in this feature; a later
  feature adds authentication, ownership checks and rate limiting before any real use. Reviewers should note, not block.
- **Caching:** `Cache-Control: no-store` on balance responses, so shared caches and browsers do not keep a balance.
- **Information disclosure:** the body carries only the requested account (AC-4); error bodies never include `amount` or `currency`;
  fixed `detail` strings as FEAT-000. `ProblemDetail.properties` are now cleared on framework errors (S-4).
- **Log handling:** framework 5xx are now logged (R-1/S-4); client disconnects are logged at DEBUG, which removes the log-flooding
  vector (S-3). `InvalidAmountException` and `InvalidAccountIdException` messages never contain input.
- **Money precision:** `BigDecimal` only, constructed from `String`; scale > 2 rejected, never rounded; negatives impossible (ADR-0011).
- **Input:** no new input; the path variable is validated as FEAT-000. No request bodies.
- **Supply chain:** no new dependency. Boot 3.5.16 EOL as FEAT-000 §12 T1 (accepted risk).

## 8. Test strategy

Levels, owners, naming and the two-context rule: as FEAT-000 §8. Unit tests: Software Engineer, TDD. Acceptance tests: QA Engineer,
package `com.banking.app.acceptance`, classes `*AcceptanceTest`.

**Where FEAT-001 acceptance tests go.** A new class `BalanceAcceptanceTest` with exactly the annotations of `AccountLookupAcceptanceTest`
(`@SpringBootTest(webEnvironment = RANDOM_PORT)` + `@AutoConfigureMockMvc`, so the cached context is shared), and AC-12 in
`UnexpectedFailureAcceptanceTest` (or a new class with identical annotations). Every method's display name is
`"FEAT-001 AC-n: ..."`. *Why the prefix:* FEAT-000 tests already carry `AC-1:` to `AC-14:` and G4 traces IDs across all
acceptance tests, so without a feature prefix the gate cannot tell the features apart (section 12, T1). The prefix still matches G4's `AC-[0-9]+:` pattern.

**Test data and isolation (shared context).** The sample accounts are now production data. Tests must not seed `ACC-0`, `ACC-1`,
`ACC-2`, `NOPE`, `acc-1` or the AC-11 64-character id. Any test that changes a sample account restores it in a `finally` block
(through `update`), so AC-13's "nothing else has happened" holds in the shared context. AC-13 is also proved on a fresh repository at unit level.

**AC-6 verification (deposit and withdraw do not exist in FEAT-001).** The part of AC-6 that FEAT-001 owns is "the balance check
reports the balance that results from accepted changes". The test applies the two accepted changes through the same atomic seam
that FEAT-002/003 will use: `repository.update(ACC-1, a -> a.withBalance(a.balance().plus(Money.of("50.00"))))`, then
`... .minus(Money.of("30.00"))`, then `GET /accounts/ACC-1/balance` must report `"120.00"`; `finally` restores `100.00`.
Unit level: `Money` plus/minus exactness, `update` storing the result. What it does **not** prove is that a deposit or withdrawal
over HTTP is applied correctly; that is FEAT-002/003's job, and their stories should carry an equivalent end-to-end AC (section 12, S1).

**AC traceability:**

| AC / BR | Test level | Notes |
|---|---|---|
| AC-1 (existing balance; BR-6) | Acceptance (MockMvc); unit (`BalanceResponse`, controller) | `GET /accounts/ACC-1/balance` → 200 `application/json`, body JSON-equal (strict) to `{"accountId":"ACC-1","amount":"100.00","currency":"EUR"}`. |
| AC-2 (EUR, 2 decimals; BR-9) | Acceptance; unit (`Money`) | `$.amount` is a JSON **string** equal to `"100.00"` (assert the raw body contains `"amount":"100.00"`), `$.currency` = `"EUR"`. Unit: `Money.of("100")`, `of("100.0")` normalise to scale 2; `of("1.005")` throws `InvalidAmountException` (never rounds); negative, `null`, `"abc"` throw; message has no input; `of("2.0").equals(of("2.00"))`. |
| AC-3 (zero is 0.00; BR-6, BR-9) | Acceptance; unit (`Money.zero()`) | `ACC-0` → 200, `"amount":"0.00"`, `"currency":"EUR"`; not 404. |
| AC-13 (fixed sample accounts; BR-11) | Acceptance; unit (`InMemoryAccountRepository`, `SampleAccounts`) | HTTP: `ACC-0` `"0.00"`, `ACC-1` `"100.00"`, `ACC-2` `"250.50"`. Unit: `new InMemoryAccountRepository()` finds exactly these three with these balances; `findById` for anything else is empty. |
| AC-14 (no credentials; BR-12) | Acceptance | `ACC-2` with no `Authorization` header and no cookies → 200 `"250.50"`. |
| AC-4 (only requested account; BR-6, BR-1) | Acceptance | Strict JSON equality for `ACC-1` (exactly 3 fields); body does not contain `ACC-2` or `250.50`. |
| AC-5 (changes nothing; BR-6) | Acceptance; unit (service never calls `save`/`update`) | 5 calls give identical bodies; `repository.findById(ACC-1)` afterwards equals `new Account(ACC-1, Money.of("100.00"))`. |
| AC-6 (net of deposits and withdrawals; BR-7) | Acceptance (via `update` seam); unit (`Money`, `update`) | As described above; restores `100.00` in `finally`. |
| AC-7 (unknown → not found; BR-1) | Acceptance | `NOPE` → 404 `application/problem+json`, fixed detail; body without `amount`, `currency`, `trace`, `com.banking`. |
| AC-8 (case; BR-2, BR-1) | Acceptance | `acc-1` → 404; body does not contain `ACC-1` or `100.00`. |
| AC-9 (65 letters; BR-2) | Acceptance | `"a".repeat(65)` → 400, identifier detail, no `amount`; distinct from 404. |
| AC-10 (disallowed char; BR-2) | Acceptance | `AC_1` → **exactly** 400. Any percent-encoded case must be sent with `get(URI.create(...))` so it is not encoded twice (R-4). |
| AC-11 (64 chars valid format; BR-2, BR-1, BR-11) | Acceptance | Use an id **different** from FEAT-000's seeded `LONG_ID`, e.g. `"b".repeat(63) + "1"`; assert length 64; → 404 with not-found detail (not 400), no `amount`. |
| AC-12 (unexpected failure; BR-5) | Acceptance (web slice); unit (`ApiExceptionHandler`) | Mocked `AccountQueryService.getAccount` throws `IllegalStateException("secret-internal-text com.banking.app.Internal")`; `GET /accounts/ACC-1/balance` → 500, fixed detail; body has none of the message, class names, `at `, `amount`, `currency`. |
| BR-7/ADR-0005 atomic update | Unit (`InMemoryAccountRepositoryTest`) | Concurrent test, section 6. Also: absent id → empty and `change` not called; `change` throws → stored account unchanged; `change` returns `null` or another id → `IllegalStateException`, account still present and unchanged. |
| Handler fixes (R-1, R-2, R-3, S-3) | Unit (`ApiExceptionHandlerTest`) | 500 through `handleExceptionInternal` → `UNEXPECTED_DETAIL`, `properties` null, one ERROR log line (Spring Boot `OutputCaptureExtension`, already in `spring-boot-starter-test`); 503 → generic detail; `HandlerMethodValidationException` on `id` → identifier detail, on another name → generic detail; `new IOException("Broken pipe")` in `handleUnexpected` → `null`, no ERROR log. |
| Caching header | Acceptance (part of AC-1) | `Cache-Control` contains `no-store`. |

**QA tasks on existing FEAT-000 acceptance tests** (QA-owned paths; the Software Engineer cannot edit them):

- `AccountLookupAcceptanceTest`, `ErrorHandlingAcceptanceTest`: remove `repository.save(new Account(new AccountId("ACC-1")))`
  (ACC-1 is now a sample account; re-seeding it would reset its balance to 0.00 and break FEAT-001 tests in the shared context).
  Keep the `LONG_ID` and `7` seeds. In FEAT-000 AC-6, compare with `new Account(new AccountId("ACC-1"), Money.of("100.00"))`.
- R-4: build percent-encoded requests with `URI.create(...)` (MockMvc `get(URI)`, `TestRestTemplate.getForEntity(URI, String.class)`)
  and assert the exact status per case (`AC%201`, `AC%C3%A91`, `AC%5F1` → 400; `AC%2F1` → whatever Tomcat does, asserted exactly
  after observing it, and documented in the QA report).
- R-5: assert 404 and `application/problem+json` for `/actuator/health/liveness` and `/actuator/health/db` and the other 404 cases.
- R-6: `POST /accounts` asserted as exactly 404 with the generic detail.

**Build and gates:** as FEAT-000 §8. Expected line coverage stays above 90 %.

## 9. Task breakdown (for Software Engineer)

Each step: failing test first, minimal code, refactor; `bash mvnw -B -ntp test` green after each step (FEAT-000 acceptance tests
included, which is why `Account(AccountId)` is kept).

1. [ ] **`Money` + `InvalidAmountException`.** Tests (`MoneyTest`): `of("100.00")`, `of("100")`, `of("100.5")` → amount scale 2 and
   `toPlainString()` `100.00` / `100.00` / `100.50`; `zero()` is `0.00`; `of("1.005")`, `of("-0.01")`, `of(null)`, `of("abc")`,
   `new Money(null)` throw `InvalidAmountException` whose message has no input; `of("2.0").equals(of("2.00"))` and equal hash codes;
   `plus`/`minus` exact (`0.10 + 0.20 = 0.30`; `100.00 + 50.00 - 30.00 = 120.00`); `of("1.00").minus(of("1.01"))` throws;
   `currency()` is `EUR`; a very large value (e.g. 30 digits) is accepted. Then implement per section 3.
2. [ ] **`Account` with balance.** Tests: rejects `null` id or balance; `new Account(id)` has `0.00`; `withBalance` returns a new
   account with the same id and the new balance and leaves the original unchanged; equality includes balance. Implement. Update
   `AccountTest` and other unit tests that build accounts.
3. [ ] **`AccountRepository.update` + `InMemoryAccountRepository`.** Tests: collection constructor stores the given accounts and
   rejects duplicate ids; `update` on an existing id stores and returns the result; on an absent id returns empty and never calls
   `change`; `change` throwing leaves the account unchanged and the exception propagates; `change` returning `null` or another id
   throws `IllegalStateException` and the account is unchanged and still present; concurrency tests from section 6. Existing tests
   switch to `new InMemoryAccountRepository(List.of())` where they need an empty store. Implement with `computeIfPresent`; add the
   Javadoc contract to the port and the read-modify-write warning to `save`.
4. [ ] **`SampleAccounts` and default seeding.** Tests: `SampleAccounts.all()` is exactly `ACC-0` `0.00`, `ACC-1` `100.00`,
   `ACC-2` `250.50`; `new InMemoryAccountRepository()` finds those three with those balances and nothing else (e.g. `NOPE`, `acc-1`
   empty). Implement.
5. [ ] **`BalanceResponse`.** Tests: `from(account)` maps id, `"100.00"`, `"EUR"`; `"0.00"` for zero; exactly three record
   components. Implement.
6. [ ] **`AccountController.getBalance`.** Plain unit test with a mocked service: delegates to `getAccount` with the right
   `AccountId`, maps to `BalanceResponse`, sets `Cache-Control: no-store`, propagates `AccountNotFoundException`. Implement per
   section 4 (no class-level `@Validated`).
7. [ ] **`ApiExceptionHandler` fixes.** Tests listed in section 8 "Handler fixes". Implement rules 6 to 8 of section 5.
8. [ ] **FEAT-000 R-7 cleanups.** In `ApiExceptionHandlerTest` use a static import for `mock`; rename `AccountResponseTest.shouldHaveExactlyOneComponent`
   to `shouldExposeOnlyIdentifier_whenInspected`; remove unneeded `throws Exception`.
9. [ ] **Verify and hand over.** `bash mvnw -B -ntp verify` green, `spotless:check` clean, no JaCoCo exclusions, no
   deposit/withdraw code or endpoints, no new dependency. Write `work/FEAT-001-balance/implementation-notes.md`, noting any
   deviation (for example if `DisconnectedClientHelper` behaves differently from section 5 rule 7).

Not for the Software Engineer: everything under `src/test/java/com/banking/app/acceptance/**`, including the FEAT-000 test fixes in
section 8 (QA Engineer).

## 10. New dependencies

None. `DisconnectedClientHelper` is part of Spring Framework 6.2 (already managed by the Boot 3.5.16 parent);
`OutputCaptureExtension` is part of `spring-boot-test` (already in `spring-boot-starter-test`).

## 11. New ADRs

- ADR-0011 Money value object and string amounts in the API (`docs/adr/0011-money-value-object-and-json-amounts.md`, status Proposed). It binds FEAT-002/003 to the same `Money` type and JSON form, so it is an ADR rather than a design-local choice (ADR-0001: affects several components and every client).

## 12. Risks and alternatives considered

**Story issues (BRs and ACs are not changed by this design):**

| # | Issue | How the design handles it |
|---|---|---|
| S1 | AC-6 presupposes accepted deposits and withdrawals, which FEAT-001 does not provide. | Verified at the repository `update` seam that FEAT-002/003 must use (section 8). Not a blocker. **Recommendation to the Product Owner:** FEAT-002/003 stories should include an end-to-end AC ("after a deposit of 50.00 and a withdrawal of 30.00 over the service, the balance check reports 120.00"). |
| S2 | AC-11's Given ("no sample account has a 64-character identifier") holds for production, but FEAT-000 acceptance tests seed a 64-character test account in the shared context. | AC-11 uses a different 64-character id that nothing seeds (section 8). |
| S3 | BR-10 "more than 2 decimal places": is `10.500` (zero third decimal) more than 2? Not relevant to FEAT-001 (no amount input). | `Money` uses the strict reading (scale > 2 rejected, ADR-0011). FEAT-002's Product Owner should confirm. |

**Technical risks:**

| # | Risk | Decision / mitigation |
|---|---|---|
| T1 | **G4 traceability is not feature-scoped:** it collects `AC-n:` from all acceptance tests, and FEAT-000 already has `AC-1:` to `AC-14:`. G4 would pass for FEAT-001 even with no FEAT-001 acceptance tests. | Display names `"FEAT-001 AC-n: ..."` (section 8) make tracing checkable by reviewers. The gate itself is harness code (human only): **for the human**, consider scoping G4 to `FEAT-NNN AC-n:` names. |
| T2 | Changing `Account` to two components would break compilation of FEAT-000 acceptance tests, which the Software Engineer may not edit, so G3 could not pass. | `Account(AccountId)` one-argument constructor (zero balance) keeps them compiling and green at G3; QA then removes the `ACC-1` re-seed (section 8). Order of stages stays as the lifecycle defines. |
| T3 | Shared cached Spring context: tests that change a sample account could break others (AC-13 "nothing else has happened"). | Restore in `finally`; unit test on a fresh repository proves the start state. |
| T4 | `computeIfPresent` holds a lock while `change` runs; a slow or re-entrant `change` would block or throw `IllegalStateException` (recursive update). | Port Javadoc rule 5; FEAT-002/003 changes are pure `Money` arithmetic. |
| T5 | `DisconnectedClientHelper` matching is heuristic (exception names and messages). Some disconnects may still be logged at ERROR. | Acceptable; the response stays generic either way. Spring's base class already handles `AsyncRequestNotUsableException`. |
| T6 | `InvalidAmountException` is unmapped in FEAT-001 and would surface as 500. | Correct for FEAT-001 (only programmer data creates `Money`); FEAT-002 maps it. |

**Alternatives considered:**

- *Add `balance` to `GET /accounts/{id}`:* one endpoint fewer, but contradicts BR-4 and the FEAT-000 tests. Rejected.
- *`application` method `getBalance(AccountId) → Money`:* returns only the money, so the response would rebuild the id from the
  request; reusing `getAccount` is simpler and keeps one read path.
- *Seeding via an `ApplicationRunner` or `@PostConstruct` calling `save`:* works, but the store would be briefly empty at startup and
  seeding would be spread across two classes. Seeding in the constructor is atomic with bean creation.
- *Per-account `ReentrantLock` map or `AtomicReference<Account>` per entry:* both are atomic too, but add code; `computeIfPresent`
  gives atomic per-key updates with no extra structure.
- *Amount as JSON number or minor units:* see ADR-0011.
- *Remove `save` from the port:* it would leave tests without a way to add fixtures and FEAT-000 tests would break; kept with a
  Javadoc restriction instead.
