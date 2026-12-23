# FEAT-002 Code Review

- **Reviewer:** Principal Engineer agent
- **Fix loop:** 0 / 3 (initial review)
- **Scope:** commits `bdda78d..35d1e8e` on `feature/FEAT-002-deposit` (`changes.diff`)
- **Date:** 2026-12-23

## Verdict

**APPROVE**

No blocker or major finding. This was a review by reading: nothing was built or run. Test results are those reported by G3, G4 and QA.
R-1 is worth fixing before FEAT-003 copies this request handling.

## Findings

| ID | Severity | Location | Finding | Why it matters | Suggested fix |
|---|---|---|---|---|---|
| R-1 | minor | `src/main/java/com/banking/app/api/RequestLimitsConfiguration.java:16` | **Design gap (QA observation).** Text or a second object after the JSON body is ignored and the first object is deposited. A property sent twice takes the last value. | The balance changes on a request that is not one clean deposit. A client that sends two objects gets one confirmation and may believe both counted. Rationale for the severity is below. | Set `spring.jackson.deserialization.fail-on-trailing-tokens=true` and `spring.jackson.parser.strict-duplicate-detection=true` in `application.properties`. Expected result: the existing generic 400. Add `FEAT-002 AC-19` tests for trailing text, a second object and a repeated `amount`. |
| R-2 | minor | `src/test/java/com/banking/app/acceptance/DepositFailureAcceptanceTest.java:97` | The AC-33 edge test says the copy is sent "alongside" the failing one, but nothing makes the two calls overlap. | It also passes when the calls run one after the other, so it does not prove the simultaneous case its name claims. AC-33 itself is covered by `ac33_failedKeyStaysFree`. | Hold the first `update` on a latch until the second call has started, or rename the test. |
| R-3 | minor | `docs/requirements/business-rules.md:4` | The status still says "Awaiting approval (G1, with FEAT-002)", although G1 was approved. | FEAT-003 builds on these rules and would read them as unapproved. | The product-owner updates the line. |

### Why R-1 is minor

- **AC-19:** it covers content that "is garbled and cannot be read". Here a complete deposit was read, so the AC as worded is not broken. The AC-19 test covers unreadable bodies only.
- **BR-5:** nothing internal is disclosed. BR-5 asks for a rejection only when a request cannot be understood, which is arguable here.
- **Money:** one deposit is recorded, for an amount the client did send, and the confirmation states the true new balance. The key still prevents double counting.
- **Design:** section 5 says a "garbled" body gives 400 but does not define trailing content or repeated properties. That is a gap in my design, not a deviation by the implementation.
- **Why fix it soon:** rejecting such bodies later would break clients that had come to rely on them. For withdrawals the same leniency would take money out.
- **Side effect:** from reading the code, content after a complete object is probably not counted against the body limit either, so design section 7 ("over about 16 KiB is always refused") would not hold for it. Failing on trailing content would also close this.

### Severity definitions

- **blocker:** incorrect behaviour, data/money loss, security vulnerability, or ADR violation
- **major:** missing test for an AC/BR, broken convention with real impact, poor error handling
- **minor:** style, naming, readability. Does not block; the SE may defer it with a reason.

## Checked

- [x] Implements every AC in the story. Each of AC-1 to AC-34 has a test labelled `FEAT-002 AC-n` whose assertions match that AC; the only label that overstates its test is the edge case in R-2.
- [x] Conforms to the design and ADRs 0005, 0011 and 0013
- [x] Conventions (`docs/conventions.md`): dependency rule, `BigDecimal` in `Money`, constructor injection, Problem Details, concurrent tests

| Area | Result |
|---|---|
| `recordOnce` | `computeIfAbsent` runs the operation at most once per key, makes copies wait, and records nothing if it throws. The deterministic unit test proves the waiting. |
| `update` inside `recordOnce` | Two separate maps, always locked key first, then account. The change function calls no repository, so there is no deadlock or recursive update. |
| Failure between balance and key | After `update` returns, only the `AcceptedDeposit` is built and stored. This is the residual risk accepted in ADR-0013. |
| Conflict check | Compares the whole `Deposit`; scale is always 2, so 10 equals 10.00. It runs outside the lock on immutable data. |
| Error mapping | Matches design section 5. Details are fixed texts, and no exception message contains input. An uncommitted response can no longer become an empty 200. |
| Regression | FEAT-001 behaviour is unchanged. The `Money` change only refuses negative scales, which sums of `Money` never have. The body limit applies to all JSON requests. |

**Not findings, already decided by the human:** DI-1, unbounded key store (BR-23), no authentication (BR-12), body limit of about 8 KiB, `10.500` rejected.

**For the FEAT-003 design:** `InvalidAmountException` now maps to 400, so an overdraft must be checked before `Money.minus` and needs its own exception (design T3).
The amount pattern sits inline in `DepositRequest`; share it if withdrawals use the same format.

## Resolved from previous iteration

| ID | Status |
|---|---|
| - | None, initial review |
