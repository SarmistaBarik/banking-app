# FEAT-002 Design: Deposit

- **Author:** Principal Engineer agent
- **Status:** Approved (G2, 2026-12-23, by the human)
- **Implements:** `work/FEAT-002-deposit/story.md` (approved 2026-12-23)
- **Constrained by:** ADR-0005 (in-memory, atomic update), ADR-0011 (Money, string amounts), ADR-0013 (Idempotency-Key, **Proposed** with this design)
- **Builds on:** `work/FEAT-001-balance/design.md` (approved). Sections marked "As FEAT-001 §n" are unchanged.

## 1. Summary

A new endpoint `POST /accounts/{id}/deposits` adds money to an existing account. The deposit key travels in the `Idempotency-Key` header.
A small key store runs each deposit at most once per key: it holds a lock on the key while the balance changes through the existing
`AccountRepository.update`. So the balance change and the used key succeed or fail together, also for simultaneous copies.

*Microservice architecture:* this is one independently deployable Spring Boot service that owns its account data and exposes REST APIs and a
health endpoint. Deposits stay in it because balance and key must change together; a separate deposit service would need a distributed transaction.

## 2. API contract

| Method | Path | Request | Success | Errors (Problem Details) |
|---|---|---|---|---|
| `POST` | `/accounts/{id}/deposits` | header `Idempotency-Key`; `application/json` `{"amount":"50.25","currency":"EUR"}` | `200` `{"accountId","balance","currency"}`, `Cache-Control: no-store` | `400`, `404`, `415`, `422`, `500` (section 5) |
| other methods | `/accounts/{id}/deposits` | | | `405` |
| all FEAT-001 endpoints | | | unchanged | unchanged |

| Input | Rule |
|---|---|
| `{id}` | As FEAT-001 §2 |
| `Idempotency-Key` | Required, `^[A-Za-z0-9-]{1,64}$`, case-sensitive, bare value without quotes (BR-20). A header sent twice is rejected: Spring joins the values with a comma, which breaks the format. |
| `amount` | Required, `^[0-9]+(\.[0-9]{1,2})?$` and greater than zero. No sign, exponent, spaces or separators. Send it as a string (ADR-0011). A JSON number is also accepted and read as its literal text, never through a `double`, so `10`, `10.5` and `"10.50"` all work (AC-21). |
| `currency` | Required, exactly `EUR` |
| Body size | Up to 8 KiB is always accepted; a larger body may be rejected with `400` (section 7) |
| Unknown properties | Ignored (Spring Boot default) |

- `balance` is the balance right after this deposit, as a 2-decimal string. The success body has exactly three properties and no transaction reference (BR-18).
- A repeat returns the same status and body as the original, with no marker that it is a repeat (BR-21).
- *Why `200` and not `201`:* no resource is created that a client could fetch.

```http
POST /accounts/ACC-1/deposits
Idempotency-Key: KEY-A
Content-Type: application/json

{"amount":"50.25","currency":"EUR"}
```
```json
{"accountId":"ACC-1","balance":"150.25","currency":"EUR"}
```

Conflicting reuse (AC-29):

```json
{"type":"about:blank","title":"Unprocessable Entity","status":422,
 "detail":"The idempotency key was already used for a different deposit.","instance":"/accounts/ACC-1/deposits"}
```

## 3. Domain model changes

All in `com.banking.app.domain`, pure Java.

| Type | Shape | Invariants / behaviour | Rule |
|---|---|---|---|
| `DepositKey` (new) | `record DepositKey(String value)`, `static final String FORMAT` | Same pattern as `AccountId`; `null` or invalid → `InvalidDepositKeyException` | BR-20 |
| `Deposit` (new) | `record Deposit(DepositKey key, AccountId accountId, Money amount)` | Components non-null; zero amount → `InvalidAmountException` (`Money` already rejects negatives). Record equality is the "same deposit" test, since `Money` always has scale 2 (`10` equals `10.00`). | BR-14, BR-22 |
| `AcceptedDeposit` (new) | `record AcceptedDeposit(Deposit deposit, Money newBalance)` | Components non-null. This is the confirmation that a repeat receives. | BR-18, BR-21 |
| `Account` (changed) | new `Account deposit(Money amount)` | Returns `withBalance(balance.plus(amount))` | BR-7 |
| `DepositRepository` (new port) | `AcceptedDeposit recordOnce(DepositKey key, Supplier<AcceptedDeposit> operation)` | Contract below | BR-19, BR-23 |
| `InvalidDepositKeyException`, `DepositKeyConflictException` (new) | `extends RuntimeException` | Fixed messages that never contain input | BR-20, BR-22 |
| `Money` (changed) | constructor also rejects `amount.scale() < 0` | Checked before `setScale`, so `1E+999999999` throws `InvalidAmountException` instead of allocating a huge number (FEAT-001 S-9). Plain numbers and sums never have a negative scale. | BR-14 |

`recordOnce` contract (as Javadoc on the port):

1. Atomic per key: for one key, `operation` never runs twice at the same time, and never again once a result is recorded.
2. If the key is recorded, returns that result without calling `operation`.
3. Otherwise runs `operation`, records its result and returns it.
4. If `operation` throws, nothing is recorded and the exception propagates.
5. `operation` must be short, return non-null, and never call `DepositRepository`. It may call `AccountRepository.update` (lock order: key, then account).

## 4. Component changes by layer

| Layer | Class / file | Change |
|---|---|---|
| domain | Types in section 3 | New or changed |
| application | `DepositService` (new) | `AcceptedDeposit deposit(Deposit deposit)`, sketch below |
| infrastructure | `InMemoryDepositRepository` (new) | `@Repository`; a `ConcurrentHashMap<String, AcceptedDeposit>` keyed by `key.value()`; `recordOnce` uses `computeIfAbsent` and throws `IllegalStateException` on a `null` result. *Why a `String` key:* see section 7, hash collisions. |
| infrastructure | `InMemoryAccountRepository` | Unchanged |
| api | `DepositController` (new) | `POST /accounts/{id}/deposits`. A separate class, so `AccountController` and its web-slice tests keep their constructor. Parameters: `id` as in FEAT-001; `@RequestHeader(name = "Idempotency-Key", required = false) @NotNull @Pattern(regexp = DepositKey.FORMAT) String idempotencyKey`; `@Valid @RequestBody DepositRequest request`. No class-level `@Validated`. |
| api | `DepositRequest` (new) | `record DepositRequest(String amount, String currency)`; both `@NotNull` and `@Pattern` (section 2; currency pattern is `Money.CURRENCY`) |
| api | `DepositResponse` (new) | `record DepositResponse(String accountId, String balance, String currency)` with `from(AcceptedDeposit)` |
| api | `RequestLimitsConfiguration` (new) | `Jackson2ObjectMapperBuilderCustomizer` bean that sets `StreamReadConstraints` with `maxDocumentLength(8192)` on the mapper's `JsonFactory` |
| api | `ApiExceptionHandler` (changed) | Section 5 |
| config | `application.properties` | Add `management.endpoint.health.probes.enabled=false` (note below) |
| build | `pom.xml` | Unchanged |

```java
public AcceptedDeposit deposit(Deposit deposit) {
  AcceptedDeposit accepted = deposits.recordOnce(deposit.key(), () -> apply(deposit));
  if (!accepted.deposit().equals(deposit)) {
    throw new DepositKeyConflictException();
  }
  return accepted;
}

private AcceptedDeposit apply(Deposit deposit) {
  Account updated = accounts.update(deposit.accountId(), a -> a.deposit(deposit.amount()))
      .orElseThrow(() -> new AccountNotFoundException(deposit.accountId()));
  return new AcceptedDeposit(deposit, updated.balance());
}
```

`DepositService` never calls `AccountRepository.save` (FEAT-001 S-12).

**`UnknownHealthPathFilter` (FEAT-001 R-1, S-8):** this design adopts the filter. It is only correct while no health groups exist, but Spring Boot
enables the probe groups by itself on Kubernetes. The new property fixes that premise; probes should use `/actuator/health`. The cosmetic path
variants in S-8 stay deferred.

**For FEAT-003:** withdraw can use the same shape: `Account.withdraw`, then `AccountRepository.update`. Nothing is generalised now, because
whether a withdrawal needs a key is not decided.

## 5. Error handling

Rows not listed: as FEAT-001 §5. `type` stays `about:blank`, as in the existing API; the status and the fixed `detail` tell the cases apart.

| Condition | Exception (source) | HTTP status | Problem `title` / fixed `detail` |
|---|---|---|---|
| Amount missing, non-numeric, negative or more than 2 decimals (AC-10 to AC-13) | `HandlerMethodValidationException`, field `amount` | 400 | `Bad Request` / `The amount is invalid. It must be a plain number greater than zero with at most 2 decimal places.` |
| Amount zero (AC-9) | `InvalidAmountException` from `Deposit` | 400 | as above |
| Currency missing or not EUR (AC-14, AC-15) | same, field `currency` | 400 | `Bad Request` / `The currency is invalid. It must be EUR.` |
| Key missing or malformed (AC-22, AC-23) | same, parameter `idempotencyKey` (`InvalidDepositKeyException` as second line) | 400 | `Bad Request` / `The Idempotency-Key header is invalid. It must be 1 to 64 letters, digits or hyphens.` |
| Identifier malformed (AC-18) | same, parameter `id` | 400 | existing identifier detail |
| Several of the faults above | same | 400 | `Bad Request` / `The request could not be processed.` |
| Body missing, garbled or too large (AC-19) | `HttpMessageNotReadableException` | 400 | `Bad Request` / `The request could not be processed.` |
| Content type not JSON | `HttpMediaTypeNotSupportedException` | 415 | `Unsupported Media Type` / `The request could not be processed.` |
| Unknown account (AC-16, AC-17) | `AccountNotFoundException` | 404 | `Not Found` / `The account was not found.` |
| Key used for another deposit (AC-29 to AC-31) | `DepositKeyConflictException` | 422 | `Unprocessable Entity` / `The idempotency key was already used for a different deposit.` |
| Anything else (AC-20) | any `Exception` | 500 | `Internal Server Error` / `An unexpected error occurred.` |

Rules for `ApiExceptionHandler` (1 to 8 are in FEAT-000 and FEAT-001):

9. **Validation details (replaces rule 8).** Map each failed parameter, or each field error when the result is a `ParameterErrors`, to its
   detail by name (`id`, `idempotencyKey`, `amount`, `currency`; any other name → generic). Exactly one distinct detail → return it; otherwise generic.
   Because the method has constrained parameters, Spring reports body faults through this exception too, not `MethodArgumentNotValidException`.
10. **Committed response (FEAT-001 S-7).** `super.handleExceptionInternal` may return `null`; still log a 5xx, then return `null` without dereferencing it.
11. **Disconnects (FEAT-001 S-10).** `handleUnexpected` also takes the `HttpServletResponse`. It returns `null` only when the response is
    committed **and** the exception is a client disconnect. Otherwise it logs and returns 500. Without this, a failed deposit could be answered with an empty `200`.

## 6. Concurrency and consistency

Lock order is always key, then account (ADR-0013). No code holding an account lock asks for a key, so there is no deadlock.

| Situation | What happens |
|---|---|
| Two deposits, different keys, one account (AC-7) | `update` serialises them on the account; no lost update |
| Two copies with one key (AC-28) | The second waits on the key, then gets the recorded confirmation |
| Different deposits with one key, same or different account (AC-30, AC-31) | The second waits, sees a recorded deposit that differs, and gets 422; its operation never runs |
| Unknown account, or failure during the change (AC-16, AC-20, AC-33) | `update` stores nothing, the exception leaves `recordOnce`, and the key is not recorded |
| Failure after the balance change | Only storing the computed result remains, so only a JVM-level error could interrupt it (accepted, ADR-0013) |

A balance check may show the new balance just before the depositor receives the confirmation. That is correct: the deposit has been applied.

## 7. Security considerations

As FEAT-001 §7, plus:

- **No access control (BR-12, FEAT-001 S-11):** any client can now change any balance. Accepted known limitation; reviewers note it, not block on it.
- **Amount size and BR-15:** there is no maximum amount as a business rule, and no digit limit. The only bound is technical: the body size. Within 8 KiB
  an amount can have thousands of digits, which `BigDecimal` handles quickly. Jackson checks the limit each time it refills its read buffer
  (about 8 KB), so a body slightly over 8 KiB may pass, and one over about 16 KiB is always refused.
- **Exponents:** rejected by the pattern at the boundary and by `Money` in the domain (FEAT-001 S-9).
- **Key store growth (BR-23):** keys never expire, so memory grows with each accepted deposit: roughly 0.5 KB per normal deposit (an estimate,
  about 500 MB per million) and several KB for extreme amounts. Rejected and repeated deposits add nothing. An unauthenticated client could fill
  the heap on purpose. Evicting keys would break BR-23, so this is an accepted risk until access control and real persistence exist.
- **Hash collisions:** a client chooses its keys, and colliding `String` hashes are easy to produce. `ConcurrentHashMap` stays fast for colliding keys only
  if they are `Comparable`; `String` is, a plain record is not. Hence the `String` map key.
- **Conflict response:** it says that the key was used, but not for which account or amount.
- **Logging:** never log the key, amount or request body. Exception messages are fixed.

## 8. Test strategy

Levels, owners and naming as FEAT-001 §8. Display names are `"FEAT-002 AC-n: ..."`.

**Acceptance set-up.** Class `DepositAcceptanceTest` with the same annotations as `BalanceAcceptanceTest`, so the context is shared. Keys cannot be
cleared, so each test uses fresh keys (for example `"KEY-A-" + UUID.randomUUID()`), and `@AfterEach` restores `ACC-0`, `ACC-1` and `ACC-2`
through `repository.update`. Every rejection test checks the status, the exact detail, and the balance through `GET .../balance`.

| AC / BR | Test level | Notes |
|---|---|---|
| AC-1, AC-2, AC-3, AC-5, AC-8 | Acceptance; unit (`Account`, `DepositService`, `DepositResponse`) | Strict JSON of the three properties, `no-store`, then a balance check |
| AC-4 | Acceptance; unit (`Money`) | `"1000000100.00"` exactly. Extra: a 1,000-digit amount is accepted |
| AC-6, AC-24, AC-25 | Acceptance; unit (`DepositKey`) | Different keys, 64-character key, keys differing only in case |
| AC-7 | Acceptance (parallel MockMvc calls released together, repeated); unit | Final balance `135.00` |
| AC-9, AC-10, AC-11, AC-12, AC-13 | Acceptance; unit (`Deposit`, `Money`) | Extra inputs: `"1E+3"`, `"1E+999999999"`, `"+1"`, `" 1"`, `""`, `null`, `10.005` as a JSON number |
| AC-14, AC-15 | Acceptance | `USD`, `eur`, missing, `null` |
| AC-16, AC-17, AC-18 | Acceptance; unit (`DepositService`) | 404 vs 400; `findById(NOPE)` is still empty |
| AC-19 | Acceptance | Truncated JSON, empty body, JSON `null`, array, and a 20 KB body → 400 generic; `text/plain` → 415 |
| AC-20 | Acceptance (failure context); unit (handler) | See below |
| AC-21, AC-27 | Acceptance; unit (`Deposit` equality) | `"10"`, `"10.5"`, and the JSON numbers `10` and `10.5` |
| AC-22, AC-23 | Acceptance; unit (`DepositKey`) | Missing, empty, 65 characters, `K_1`, header sent twice |
| AC-26 | Acceptance; unit (`DepositService`) | Repeat returns `110.00`; balance check says `135.00` |
| AC-28, AC-31 | Acceptance (parallel, repeated); unit (`InMemoryDepositRepository`, deterministic) | See below |
| AC-29, AC-30, AC-32 | Acceptance; unit (`DepositService`) | 422, and both balances checked. Extra for AC-30: the two accounts at the same moment, exactly one accepted |
| AC-33 | Acceptance (failure context); unit (`InMemoryDepositRepository`) | See below |
| AC-34 | Acceptance (restart) | See below |

- **AC-20 and AC-33:** class `DepositFailureAcceptanceTest`, `@SpringBootTest` + `@AutoConfigureMockMvc` with `@MockitoSpyBean AccountRepository`.
  Make `update` throw `IllegalStateException("secret-internal-text ...")`; the deposit returns 500 without internals and the balance is still `100.00`.
  Then restore the real method and send the same request with the same key: 200 and `110.00`.
- **AC-34:** class `DepositRestartAcceptanceTest`. Start `BankingApplication` with `SpringApplicationBuilder` and `server.port=0`, deposit over HTTP with a
  fixed key, close the context, start a new one, send the same request: 200 and `110.00`. Close both contexts in `finally`.
- **Deterministic concurrency (unit):** thread A's operation waits on a latch inside `recordOnce`. Thread B calls with the same key and must not complete.
  After release, both return A's result and B's operation never ran. All waits have timeouts.
- **Existing tests:** FEAT-000 and FEAT-001 acceptance tests stay unchanged. QA may fix FEAT-001 review findings R-3 to R-6 in its own files.

## 9. Task breakdown (for Software Engineer)

Each step: failing test first, minimal code, refactor; `bash mvnw -B -ntp test` green after each step.

1. [ ] **`Money` hardening.** `of("1E+3")`, `of("1E+999999999")` and `of("1E+2147483647")` throw `InvalidAmountException`; existing tests stay green.
2. [ ] **`DepositKey`, `Deposit`, `AcceptedDeposit`, the two exceptions, `Account.deposit`.** Test formats, null handling, the zero amount, and equality of `10` and `10.00`.
3. [ ] **`DepositRepository` and `InMemoryDepositRepository`.** Test each contract point in section 3 and the deterministic concurrency test in section 8.
4. [ ] **`DepositService`.** With real in-memory repositories: accept, repeat after another deposit, conflict by amount and by account, unknown account leaves the
   key free, failing `update` leaves the key free, `save` never called. Concurrent: 8 threads with different keys (exact total), and one key on two accounts (one accepted).
5. [ ] **`ApiExceptionHandler`.** Rules 9 to 11 and the new mappings. Adapt the existing disconnect test: committed response → `null`; not committed → 500 with an ERROR log.
6. [ ] **`DepositRequest`, `DepositResponse`, `DepositController`.** Unit tests for the mapping and `no-store`, plus a `@WebMvcTest(DepositController.class)` test
   proving that each single fault gives its own detail (this verifies rule 9 against the real Spring behaviour).
7. [ ] **`RequestLimitsConfiguration` and the probes property.** Test with a mapper built by the customised builder, reading from an `InputStream`: 8,192 bytes accepted, 20 KB refused.
8. [ ] **Review clean-ups.** FEAT-001 R-2 (assert that `AccountQueryService` never calls `update`) and R-5 (imports in `ApiExceptionHandlerTest`).
9. [ ] **Verify and hand over.** `bash mvnw -B -ntp verify` green, `spotless:check` clean. Write `work/FEAT-002-deposit/implementation-notes.md` with any deviation.

Not for the Software Engineer: anything under `src/test/java/com/banking/app/acceptance/**` (QA Engineer).

## 10. New dependencies

None. `StreamReadConstraints` is in the Jackson version already on the classpath, and `@MockitoSpyBean` is in Spring Framework 6.2.

## 11. New ADRs

- ADR-0013 Idempotency-Key header and once-only recording of deposits (`docs/adr/0013-idempotency-key-for-deposits.md`, status Proposed). It is an ADR because
  every client depends on the header and the lock order binds later features.

## 12. Risks and alternatives considered

**Story:** no change needed. One reading to confirm: `10.500` is rejected as having more than 2 decimal places, although its value equals 10.50.
This follows the strict reading of BR-10 in ADR-0011; the story does not mention the case.

| # | Risk | Decision / mitigation |
|---|---|---|
| T1 | The key store grows without limit, and a hostile client can speed that up | Accepted because of BR-23 and BR-12 (section 7); revisit with persistence |
| T2 | The body limit is, strictly speaking, a ceiling on amounts (thousands of digits) | Technical protection, far beyond any real amount; the human approves it with this design |
| T3 | `InvalidAmountException` now maps to 400, so an internal `Money` error would look like a client error | No such path exists in deposit or balance. FEAT-003 must check the balance before `minus` and use its own exception |
| T4 | Framework behaviour assumed here (validation exception type, Jackson limit) was not run during design | Tasks 6 and 7 test both; a deviation comes back to the Principal Engineer |

**Alternatives considered** (key transport, `409`, other locking: see ADR-0013):

- *Reuse `BalanceResponse`:* saves a class, but `amount` in a deposit reply could be read as the deposited amount. `balance` is unambiguous.
- *Accept only JSON strings for `amount`:* stricter, but needs custom Jackson configuration, and reading a number's literal text is already exact.
- *A fixed digit limit in the amount pattern:* a precise limit, but it states a maximum amount and so contradicts BR-15 more directly than a body limit.
- *A servlet filter for the body size:* exact to the byte, but needs stream wrapping for chunked requests; the Jackson setting is a few lines.
