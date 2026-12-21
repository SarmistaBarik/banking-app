# FEAT-000 QA Report

- **Author:** QA Engineer agent
- **Date:** 2026-12-21
- **Result:** PASS
- **Run:** `./mvnw -B -ntp verify`: 60 tests, 0 failures; 23 of them acceptance

## Acceptance-criteria traceability

| AC | Test class#method | Status |
|---|---|---|
| AC-1 | ApplicationStartupAcceptanceTest#ac1_startsAndAcceptsRequests | ✅ |
| AC-2 | ApplicationStartupAcceptanceTest#ac2_healthIsUpWithoutDetails | ✅ |
| AC-3 | ApplicationStartupAcceptanceTest#ac3_otherActuatorEndpointsDoNotExist | ✅ |
| AC-4 | AccountLookupAcceptanceTest#ac4_existingAccountReturned | ✅ |
| AC-5 | AccountLookupAcceptanceTest#ac5_noMonetaryInformation | ✅ |
| AC-6 | AccountLookupAcceptanceTest#ac6_lookupChangesNothing | ✅ |
| AC-7 | AccountLookupAcceptanceTest#ac7_unknownAccountNotFound | ✅ |
| AC-8 | AccountLookupAcceptanceTest#ac8_tooLongRejected | ✅ |
| AC-9 | AccountLookupAcceptanceTest#ac9_disallowedCharacterRejected | ✅ |
| AC-10 | AccountLookupAcceptanceTest#ac10_maxLengthAccepted | ✅ |
| AC-11 | AccountLookupAcceptanceTest#ac11_singleCharAccepted | ✅ |
| AC-12 | ErrorHandlingAcceptanceTest#ac12_unknownAddress, #ac12_unsupportedAction | ✅ |
| AC-13 | UnexpectedFailureAcceptanceTest#ac13_unexpectedFailureDoesNotLeak | ✅ |
| AC-14 | AccountLookupAcceptanceTest#ac14_caseSensitive | ✅ |

## Additional edge cases tested

| Case | Test | Status |
|---|---|---|
| Real HTTP 405 has `Allow` (GET, no DELETE) and generic body | ApplicationStartupAcceptanceTest#ac12_edge_realHttp405 | ✅ |
| Real HTTP 400 via `@Pattern` (`AC%5F1`) | ApplicationStartupAcceptanceTest#ac9_edge_realHttpInvalidId | ✅ |
| Actuator env/info/beans/metrics/configprops/heapdump and `/actuator` give 404 with no property values; health sub-paths show no components | ApplicationStartupAcceptanceTest#ac3_* | ✅ |
| POST to `/actuator/env` not served | ApplicationStartupAcceptanceTest#ac3_edge_postDoesNotLeak | ✅ |
| 63 chars plus `_` is invalid | AccountLookupAcceptanceTest#ac9_edge_boundaryWithBadChar | ✅ |
| Space, dot, non-ASCII, `*` rejected with 400 | AccountLookupAcceptanceTest#ac9_disallowedCharacterRejected | ✅ |
| 400 body has no validation internals | ErrorHandlingAcceptanceTest#ac8_edge_400BodyHasNoInternals | ✅ |
| POST/PUT on account, `/accounts`, `/accounts/`, `/` | ErrorHandlingAcceptanceTest#ac12_edge_* | ✅ |
| Exception with null message gives generic 500 | UnexpectedFailureAcceptanceTest#ac13_edge_nullMessage | ✅ |

## Coverage

Line: 94.3 % (50/53 covered; threshold 80 %) · Branch: not totalled (about 90 % by package counters)

## Defects found

None.

Observation (not a defect): Problem Details bodies echo the request path in `instance` (for example `/accounts/NOPE`). This is the client's own input, not internal data, and the story does not forbid it. My first AC-7 draft wrongly asserted its absence and was corrected.
