# FEAT-002 Code Review

- **Reviewer:** Principal Engineer agent
- **Fix loop:** 1 / 3 (re-review)
- **Scope:** fix commit `a469646` on `feature/FEAT-002-deposit`; the rest of `bdda78d..5484236` was reviewed in the initial review and not repeated
- **Date:** 2026-12-23

## Verdict

**APPROVE**

R-1, S-13 and S-14 are resolved. No blocker or major finding is open; the open minor ones do not block.
This was a review by reading: nothing was built or run. Test results are those of G3 and G4 (314 tests passed).

## Findings

| ID | Severity | Location | Finding | Why it matters | Suggested fix |
|---|---|---|---|---|---|
| R-2 | minor (open, deferred) | `src/test/java/com/banking/app/acceptance/DepositFailureAcceptanceTest.java:97` | The AC-33 edge test says the copy is sent "alongside" the failing one, but nothing makes the two calls overlap. | It also passes when the calls run one after the other. AC-33 itself is covered by `ac33_failedKeyStaysFree`. | Hold the first `update` on a latch until the second call has started, or rename the test. |
| R-3 | minor (open, deferred) | `docs/requirements/business-rules.md:4` | The status still says "Awaiting approval (G1, with FEAT-002)", although G1 was approved. | FEAT-003 builds on these rules and would read them as unapproved. | The product-owner updates the line. |
| R-4 | minor (new) | `work/FEAT-002-deposit/qa-report.md:7`, `:76-78`; PR 11 description | Both predate the fix: they give 307 tests (G4 now counts 314) and say that text after the JSON body is ignored and a repeated property takes the last value. | The human reads them when deciding on the merge, and they describe behaviour that no longer exists. | The qa-engineer updates the report, the orchestrator the PR description. No code change. |

### Severity definitions

- **blocker:** incorrect behaviour, data/money loss, security vulnerability, or ADR violation
- **major:** missing test for an AC/BR, broken convention with real impact, poor error handling
- **minor:** style, naming, readability. Does not block; the SE may defer it with a reason.

## Checked

- [x] Implements every AC in the story: AC-1 to AC-34 were checked in the initial review; the fix adds AC-19 cases
- [x] Conforms to the design and ADRs: the fix uses the existing generic 400 of design section 5 and adds no dependency
- [x] Conventions (`docs/conventions.md`)

The two settings, checked against the code and from knowledge of Jackson and Spring Boot 3.5:

| Question | Result |
|---|---|
| Do the settings reach the mapper that reads requests? | Yes. Spring Boot applies them to the mapper it builds, and `@WebMvcTest` loads the same `application.properties`, so the tests use the real settings. |
| Do they work with the size limit? | Yes. The customizer changes only the read constraints of the same factory and does not reset the features. The case with 20 KB of trailing whitespace proves it: only the size limit can refuse that body. Design section 7 ("over about 16 KiB is always refused") now also holds for content after the object. |
| Is the error correct? | Yes. All three faults are Jackson processing errors, which become `HttpMessageNotReadableException` and the generic 400. No input is echoed. |
| Is money safe? | Yes. The body is read completely before the controller runs. The tests assert that `DepositService` is never called, so neither balance nor key changes. |
| Does it break anything? | No. `DepositController` has the only request body, and the other endpoints only write JSON. Valid bodies, trailing whitespace and unknown properties are still accepted. A repeated unknown property is now refused too, which is consistent. |

**Confirmation asked for in S-14:** refusing repeated properties is the intended design. The approved design does not state either rule, so the FEAT-003 design
should: a request body is one JSON document with no repeated property.

**For the FEAT-003 design** (from the initial review): `InvalidAmountException` maps to 400, so an overdraft must be checked before `Money.minus` and needs
its own exception (design T3). Share the amount pattern in `DepositRequest` if withdrawals use the same format.

## Resolved from previous iteration

| ID | Status |
|---|---|
| R-1 | **Resolved** in `a469646`: both settings are on, with tests for trailing text, a second object, a 20 KB tail and a repeated `amount` or `currency` |
| S-13 | **Resolved** from the code-review side by the same change; the security-reviewer gives its own status |
| S-14 | **Resolved** from the code-review side by the same change; design intent confirmed above |
| R-2 | Not resolved, deliberately left open (minor) |
| R-3 | Not resolved, deliberately left open (minor) |
| S-15 | Not resolved, deliberately left open (minor): shared key space. The ADR-0013 follow-up is for the principal-engineer in a later design stage. |
| S-16 | Not resolved, accepted risk (minor): no access control (BR-12) |
