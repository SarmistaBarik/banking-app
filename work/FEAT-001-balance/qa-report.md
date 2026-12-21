# FEAT-001 QA Report

- **Author:** QA Engineer agent
- **Date:** 2026-12-21
- **Result:** PASS

Run (G4 loop 2): `./mvnw -B -ntp verify` gives BUILD SUCCESS, 114 tests, 0 failures, 0 errors, 0 skipped. All 14 FEAT-001 ACs
pass. D-1 is verified fixed (UnknownHealthPathFilter).

## Acceptance-criteria traceability

Test class `BalanceAcceptanceTest` unless noted. Display names start with `FEAT-001 AC-n:`.

| AC | Test method | Status |
|---|---|---|
| AC-1 | ac1_balanceReturned (also checks `Cache-Control: no-store`) | PASS |
| AC-2 | ac2_amountTwoDecimalsWithCurrency | PASS |
| AC-3 | ac3_zeroBalance | PASS |
| AC-4 | ac4_onlyRequestedAccount | PASS |
| AC-5 | ac5_readOnly | PASS |
| AC-6 | ac6_reflectsAcceptedChanges (through the `update` seam, as design section 8) | PASS |
| AC-7 | ac7_unknownAccount | PASS |
| AC-8 | ac8_caseSensitive | PASS |
| AC-9 | ac9_tooLong | PASS |
| AC-10 | ac10_disallowedCharacters (`AC_1`, `AC.1`, `AC%201`, `AC%C3%A91`, `AC%5F1`, `AC*1`, all exactly 400) | PASS |
| AC-11 | ac11_maxLengthValidButUnknown | PASS |
| AC-12 | `UnexpectedFailureAcceptanceTest#feat001Ac12_balanceFailureDoesNotLeak` | PASS |
| AC-13 | ac13_sampleAccounts | PASS |
| AC-14 | ac14_noCredentialsNeeded | PASS |

## Additional edge cases tested

| Case | Test | Status |
|---|---|---|
| Concurrent updates and readers on one account: no torn reads, no lost update (4 writers x 100, final 4.00) | ac5_edge_concurrentReadsSeeWholeBalances | PASS |
| `GET /accounts/{id}` still returns only the identifier (BR-4) | ac1_edge_accountLookupUnchanged | PASS |
| POST/DELETE on the balance resource: 405 with generic detail | ac6_edge_writesNotSupported | PASS |
| `/accounts//balance` yields 400/404 and no amount | ac7_edge_noIdentifier | PASS |
| FEAT-000 fixes: ACC-1 re-seed removed, AC-6 compares with 100.00, percent-encoded ids via `URI.create` (all exactly 400, incl. `AC%2F1`), `POST /accounts` exactly 404 with generic detail | AccountLookupAcceptanceTest, ErrorHandlingAcceptanceTest, ApplicationStartupAcceptanceTest | PASS |
| FEAT-000 R-5: `/actuator/health/liveness` and `/actuator/health/db` give 404 with `application/problem+json` | ApplicationStartupAcceptanceTest#ac3_otherActuatorEndpointsDoNotExist | PASS (D-1 fixed) |

Amount scale/format is not input-reachable in FEAT-001 (no request body); it is covered at unit level by `MoneyTest`.

## Coverage

Line: 98 % (113 of 115; only `BankingApplication.main` missed) · Branch: 100 % (threshold 80 %)

## Defects found

| ID | Description | Severity | Repro test |
|---|---|---|---|
| D-1 | `GET /actuator/health/liveness` and `/actuator/health/db` return 404 with **no content type** (empty body, from the actuator's own handling), not `application/problem+json` as design section 8 (R-5) expects. Status 404 and no information disclosure are correct. Either the Software Engineer makes the handler cover these paths, or the Principal Engineer and human accept the actuator's own 404 and the assertion changes (QA may not loosen it unilaterally). | minor | ApplicationStartupAcceptanceTest#ac3_otherActuatorEndpointsDoNotExist. **Status: verified fixed** in loop 2; test unchanged and now passes. |
