# FEAT-002 QA Report

- **Author:** QA Engineer agent
- **Date:** 2026-12-23
- **Result:** PASS

`./mvnw -B -ntp clean verify`: 307 tests, 0 failures, 0 errors, 0 skipped. `spotless:check` clean.

## Acceptance-criteria traceability

Classes: `A` = `DepositAcceptanceTest`, `F` = `DepositFailureAcceptanceTest`, `R` = `DepositRestartAcceptanceTest`.
Every test is labelled `FEAT-002 AC-n:`.

| AC | Test class#method | Status |
|---|---|---|
| AC-1 | A#ac1_acceptedAndConfirmed | ✅ |
| AC-2 | A#ac2_emptyAccount | ✅ |
| AC-3 | A#ac3_smallestAmount | ✅ |
| AC-4 | A#ac4_veryLargeDeposit | ✅ |
| AC-5 | A#ac5_onlyRequestedAccount | ✅ |
| AC-6 | A#ac6_differentKeysBothCount | ✅ |
| AC-7 | A#ac7_simultaneousDeposits | ✅ |
| AC-8 | A#ac8_noCredentials | ✅ |
| AC-9 | A#ac9_zeroRejected | ✅ |
| AC-10 | A#ac10_negativeRejected | ✅ |
| AC-11 | A#ac11_nonNumericRejected | ✅ |
| AC-12 | A#ac12_missingAmountRejected | ✅ |
| AC-13 | A#ac13_threeDecimalsRejected | ✅ |
| AC-14 | A#ac14_otherCurrencyRejected | ✅ |
| AC-15 | A#ac15_missingCurrencyRejected | ✅ |
| AC-16 | A#ac16_unknownAccount | ✅ |
| AC-17 | A#ac17_caseSensitiveAccount | ✅ |
| AC-18 | A#ac18_invalidIdentifier | ✅ |
| AC-19 | A#ac19_garbledRejectedGenerically | ✅ |
| AC-20 | F#ac20_failureDoesNotLeak | ✅ |
| AC-21 | A#ac21_fewerDecimals | ✅ |
| AC-22 | A#ac22_missingKey | ✅ |
| AC-23 | A#ac23_invalidKey | ✅ |
| AC-24 | A#ac24_maxLengthKey | ✅ |
| AC-25 | A#ac25_keysAreCaseSensitive | ✅ |
| AC-26 | A#ac26_repeat | ✅ |
| AC-27 | A#ac27_sameAmountDifferentText | ✅ |
| AC-28 | A#ac28_simultaneousCopies | ✅ |
| AC-29 | A#ac29_differentAmount | ✅ |
| AC-30 | A#ac30_differentAccount | ✅ |
| AC-31 | A#ac31_simultaneousDifferentDeposits | ✅ |
| AC-32 | A#ac32_rejectedKeyStaysFree | ✅ |
| AC-33 | F#ac33_failedKeyStaysFree | ✅ |
| AC-34 | R#ac34_restartForgetsKeys (real HTTP) | ✅ |

## Additional edge cases tested

| Case | Test | Status |
|---|---|---|
| 32 simultaneous different deposits; 32 copies of one | A#ac7_edge_manySimultaneousDeposits, A#ac28_edge_manyCopies | ✅ |
| One key on two accounts at once | A#ac30_edge_simultaneousAccounts | ✅ |
| Used key with an unknown account is a conflict | A#ac30_edge_unknownAccountWithUsedKey | ✅ |
| Copy sent while the first one fails: counted once | F#ac33_edge_simultaneousCopyOfFailingDeposit | ✅ |
| No kind of rejection uses up the key | A#ac32_edge_everyRejectionKeepsKeyFree | ✅ |
| 1,000-digit amount; amounts as JSON numbers | A#ac4_edge_thousandDigits, A#ac21_edge_jsonNumbers | ✅ |
| Key header sent twice; wrong content type and method | A#ac23_edge_headerTwice, A#ac19_edge_contentTypeAndMethod | ✅ |

FEAT-001 review findings R-3 to R-6 are fixed in the acceptance tests. R-3: `/accounts//balance` gives exactly 404
"The account was not found." (the double slash collapses to a lookup of account `balance`).

## Coverage

Line: 98.9 % (threshold 80 %) · Branch: 100 %

## Defects found

| ID | Description | Severity | Repro test |
|---|---|---|---|
| - | None | | |

Observation, not counted as a defect because story and design do not decide it: a readable JSON object followed by
other text (`{...} garbage`, or a second object) is accepted and the first object is deposited; with a property
sent twice, the last value is used. Observed with a temporary probe, so no test pins it.
DI-1 was accepted by the human and is not a defect.
