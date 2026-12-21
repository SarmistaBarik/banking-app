# FEAT-001 Implementation notes

Built design section 9 steps 1 to 8 as specified: `Money`, `InvalidAmountException`, `Account` with balance, `AccountRepository.update`,
`InMemoryAccountRepository` (collection constructor, `computeIfPresent`), `SampleAccounts`, `BalanceResponse`, `GET /accounts/{id}/balance`,
`ApiExceptionHandler` rules 6 to 8, R-7 cleanups. No new dependency.

Deviations: none. `DisconnectedClientHelper` treats `IOException("Broken pipe")` as a disconnect, as designed.

Note: rule 8 uses `allMatch`, so a validation exception with no results yields the identifier detail (vacuous truth); not reachable today.

DESIGN ISSUES: none.

Build: `./mvnw -B -ntp verify` green (94 tests); `spotless:check` clean.

## Fix G4 loop 1/3 (QA defect D-1)

Unknown health sub-paths (`/actuator/health/liveness`, `/actuator/health/db`) returned an empty 404: the actuator
endpoint answers without raising an exception, so `ApiExceptionHandler` never saw it. Added `api/UnknownHealthPathFilter`,
a servlet filter that answers any path below `/actuator/health/` (no health groups are configured) with 404
`application/problem+json` and the fixed generic detail. Unit test: `UnknownHealthPathFilterTest`. No new dependency.
Build: `./mvnw -B -ntp verify` green (114 tests incl. all acceptance); spotless clean.
