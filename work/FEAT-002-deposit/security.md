# FEAT-002 Security Review

- **Reviewer:** Security Reviewer agent
- **Fix loop:** 1 / 3  (0 = initial review; n = re-review after the n-th G5 fix loop)
- **Scope:** fix commit `a469646` (two Jackson settings, 7 web-layer cases) on `feature/FEAT-002-deposit`, read in `changes.diff` and the working tree.
  Unchanged code was reviewed in loop 0 (`bdda78d..35d1e8e`) and not reviewed again.
- **Date:** 2026-12-23

## Verdict

**APPROVE**

Rule: any `blocker` or `major` finding ⇒ CHANGES REQUESTED (gate G5 fails).

S-13 (major) and S-14 are resolved. No blocker or major finding is open; the remaining findings are minor.

This was a review by reading only. I ran nothing. Test results are those of gates G3-2 and G4-2 (314 test cases, all passing).
Statements about Jackson and Spring internals come from knowledge of the libraries, except where a test is cited.

Decided by the human and not raised as findings: DI-1, unbounded key store (BR-23), no authentication (BR-12), body limit of about 8 KiB, `10.500` rejected.

## Findings

All open findings are minor. S-15, S-16, R-2 and R-3 were deliberately left open in this loop.

| ID | Severity | Location | Finding | Why it matters (attack / failure scenario) | Suggested fix |
|---|---|---|---|---|---|
| S-15 | minor (open, for human triage; no code change requested) | `src/main/java/com/banking/app/infrastructure/InMemoryDepositRepository.java:19-29`; ADR-0013 | All callers share one key space, because there is no caller identity to scope keys by (BR-12, BR-22). The design assumes that callers choose keys nobody else uses, but the contract does not say so. | (1) Two clients that number their keys `1`, `2`, ... both deposit 10.00 into `ACC-1` with key `1`. The second gets `200` with the first one's confirmation, and its money is never added. (2) An attacker uses up predictable keys with 0.01 deposits, so real deposits get `422` until restart. | State in the API documentation that keys must be unguessable, for example a random UUID. When authentication arrives, scope keys per caller; add this to the ADR-0013 follow-ups (owner: principal-engineer). |
| S-16 | minor (open, accepted risk; continues FEAT-001 S-11) | `src/main/java/com/banking/app/api/DepositController.java:31-46` | Any network client can change the balance of any account, without authentication, ownership check or rate limit. | Identifiers are predictable (`ACC-0` to `ACC-2`), so scripted deposits can falsify every balance. | None in FEAT-002. Keep BR-12 visible in the PR description, and cover authentication, per-account authorisation and rate limiting before any real use. |
| S-17 | minor (new) | `src/test/java/com/banking/app/api/RequestLimitsConfigurationTest.java:18-33` | The "exactly 8,192 bytes is accepted" test builds its own mapper without the two new settings. The web-layer tests use the real mapper, but none sends a body of exactly 8 KiB. | Looking for trailing content makes Jackson read to the end of the body, which adds one more size check. From reading, 8,192 bytes still pass because only a larger total is refused. If a Jackson upgrade changed that, valid deposits near the limit would get `400` unnoticed. No money is at risk. | Add a web-layer case with a valid body of exactly 8,192 bytes that expects `200`. May be deferred (owner: software-engineer). |

**Note on an accepted risk (T1, no action):** the estimate of 0.5 KB per normal deposit holds only while balances are small. After one deposit
with thousands of digits, every later confirmation for that account stores a balance of that size, so each normal deposit also costs several KB.

**Note for QA (no finding):** the observation at the end of `qa-report.md` (trailing content accepted, last duplicate used) and its count of 307 tests
describe the state before this fix.

### Severity definitions

- **blocker:** incorrect behaviour, data/money loss, security vulnerability, or ADR violation
- **major:** missing test for an AC/BR, broken convention with real impact, poor error handling
- **minor:** style, naming, readability. Does not block; the SE may defer it with a reason.

## Checked

- [x] Implements every AC in the story: security-relevant ACs only; the AC-19 gap is closed
- [x] Conforms to the design and ADRs: design sections 5 and 7 now also hold for content after the JSON object
- [x] Conventions (`docs/conventions.md`)
- [x] Security areas, for the fix:
  - **Settings and size limit together:** the customizer changes only the read constraints of the mapper's factory, so it does not undo the two settings.
    `DepositControllerWebTest` proves the combination: it uses the application's mapper with `RequestLimitsConfiguration` imported.
    A small object followed by 20 KB of text, or by 20 KB of whitespace, is refused.
  - **Balance on rejection:** the new rejection cases assert that `DepositService` is never called, so no balance changes and no key is used up.
  - **Effect on other requests:** the settings apply to every JSON body the application reads, but the deposit is the only endpoint with a body. They affect reading only, so
    responses are unchanged. Short trailing whitespace is still accepted (tested). FEAT-003 inherits the strict behaviour, which is the safe default for withdrawals.
  - **Unknown properties:** still ignored as designed, but an unknown property sent twice is now refused too. That is consistent with "no property twice".
  - **Information disclosure:** Jackson's message can contain a property name from the request, but the response has only the fixed generic detail. The handler does not log 4xx errors.
  - **Resource use:** duplicate detection keeps the property names of one body in memory, bounded by the body limit.
  - **Dependencies and configuration:** `pom.xml` is unchanged and there are no secrets. No dependency scan output was provided, so no CVE check was done.
  - **Money precision and concurrency:** not touched by the fix; the loop 0 result stands (no double crediting, lost update or rounding found).

## Resolved from previous iteration

| ID | Status |
|---|---|
| S-13 (major, content after the JSON object ignored) | **Resolved.** `spring.jackson.deserialization.fail-on-trailing-tokens=true`. Tested through the web layer: object + text, two objects, 20 KB tail → generic `400`, nothing deposited. |
| S-14 (minor, property sent twice) | **Resolved.** `spring.jackson.parser.strict-duplicate-detection=true`, recommended by the Principal Engineer in R-1. Tested for a duplicate `amount` and a duplicate `currency`. |
| S-15 (minor, shared key space) | Open, deliberately (see Findings). |
| S-16 (minor, no access control) | Open, accepted risk (see Findings). |
| R-1 (code review, same problem as S-13 and S-14) | **Resolved** by the same fix. |
| R-2 (code review, AC-33 edge test does not force an overlap) | Open, deliberately. Test quality only; owner: qa-engineer. |
| R-3 (code review, stale status in `business-rules.md`) | Open, deliberately. Line 4 still says "Awaiting approval"; owner: product-owner. |

FEAT-001 findings, status from loop 0 and unchanged: S-7, S-9 and S-10 resolved; S-8 partly resolved (path variants deferred by the design);
S-11 continued as S-16; S-12 resolved for deposit, check again in FEAT-003.
