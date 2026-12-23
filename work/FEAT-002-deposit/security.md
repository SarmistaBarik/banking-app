# FEAT-002 Security Review

- **Reviewer:** Security Reviewer agent
- **Fix loop:** 0 / 3  (0 = initial review; n = re-review after the n-th G5 fix loop)
- **Scope:** `work/FEAT-002-deposit/changes.diff` (merge-base `bdda78d` with `master` up to the working tree at `35d1e8e`) on `feature/FEAT-002-deposit`
- **Date:** 2026-12-23

## Verdict

**CHANGES REQUESTED**

Rule: any `blocker` or `major` finding ⇒ CHANGES REQUESTED (gate G5 fails).

There is one major finding (S-13): a body that is not valid JSON as a whole can still credit money. The fix is small.
The core is sound: I found no path to double crediting, a lost update, rounding or a balance change on a rejected deposit.

This was a review by reading only. I ran nothing; statements about Jackson and Spring internals come from knowledge of the libraries,
except where a test or the QA observation is cited.

Decided by the human and not raised as findings: DI-1, unbounded key store (BR-23), no authentication (BR-12), body limit of about 8 KiB, `10.500` rejected.

## Findings

| ID | Severity | Location | Finding | Why it matters (attack / failure scenario) | Suggested fix |
|---|---|---|---|---|---|
| S-13 | major | `src/main/java/com/banking/app/api/RequestLimitsConfiguration.java:16-26`; `DepositController.java:39` | Anything after the first JSON object is ignored, so a body that is not a valid JSON document is accepted and credited (QA observation). Jackson's `FAIL_ON_TRAILING_TOKENS` is off by default and is not enabled. | A faulty client or proxy joins two bodies: `{"amount":"10.00","currency":"EUR"}{"amount":"500.00","currency":"EUR"}`. The service credits 10.00, answers `200` and silently drops the 500.00. `{...} garbage` is credited too. Design section 5 maps a garbled body to `400`, and AC-19, BR-5 and BR-8 expect a rejection with no balance change. The AC-19 tests only cover bodies that are garbled from the start or truncated. It also weakens the size limit: a tail after the object is not parsed, so a body over 16 KiB can pass, although design section 7 says it is always refused. *Why not blocker:* the amount credited is one the caller sent, the confirmation shows the new balance, and no other customer's money can be reached. | Enable `DeserializationFeature.FAIL_ON_TRAILING_TOKENS` (in the existing customizer, or `spring.jackson.deserialization.fail-on-trailing-tokens=true`). Test through the web layer: object + text, two objects, and a small object + 20 KB tail give `400` generic with the balance unchanged; trailing whitespace is still accepted. No new dependency. |
| S-14 | minor | same as S-13 | A property sent twice takes the last value (QA observation). | `{"amount":"10.00","amount":"1000.00","currency":"EUR"}` credits 1000.00. If a gateway, fraud check or audit log later reads the first value, it approves or records 10.00 while 1000.00 is credited. *Why minor:* JSON syntax permits duplicate names, so AC-19 does not clearly cover it, and no such component exists today. | Fix together with S-13: enable strict duplicate detection (`StreamReadFeature.STRICT_DUPLICATE_DETECTION`, or `spring.jackson.parser.strict-duplicate-detection=true`) and add a test for a duplicate `amount` and `currency`. Neither story nor design decides this, so the Principal Engineer should confirm it. |
| S-15 | minor (for human triage; no code change requested) | `src/main/java/com/banking/app/infrastructure/InMemoryDepositRepository.java:19-29`; ADR-0013 | All callers share one key space, because there is no caller identity to scope keys by (BR-12, BR-22). The design assumes that callers choose keys nobody else uses, but the contract does not say so. | (1) Two clients that number their keys `1`, `2`, ... both deposit 10.00 into `ACC-1` with key `1`. The second gets `200` with the first one's confirmation, and its money is never added. (2) An attacker uses up predictable keys with 0.01 deposits, so real deposits get `422` until restart. | State in the API documentation that keys must be unguessable, for example a random UUID. When authentication arrives, scope keys per caller; add this to the ADR-0013 follow-ups (owner: principal-engineer). |
| S-16 | minor (accepted risk, for the record; continues FEAT-001 S-11) | `src/main/java/com/banking/app/api/DepositController.java:31-46` | Any network client can now change the balance of any account, without authentication, ownership check or rate limit. | Identifiers are predictable (`ACC-0` to `ACC-2`), so scripted deposits can falsify every balance. The impact has grown from reading balances to changing them. | None in FEAT-002. Keep BR-12 visible in the PR description, and cover authentication, per-account authorisation and rate limiting before any real use. |

**Note on an accepted risk (T1, no action):** the estimate of 0.5 KB per normal deposit holds only while balances are small. After one deposit
with thousands of digits, every later confirmation for that account stores a balance of that size, so each normal deposit also costs several KB.

### Severity definitions

- **blocker:** incorrect behaviour, data/money loss, security vulnerability, or ADR violation
- **major:** missing test for an AC/BR, broken convention with real impact, poor error handling
- **minor:** style, naming, readability. Does not block; the SE may defer it with a reason.

## Checked

- [ ] Implements every AC in the story: security-relevant ACs checked; AC-19 is incomplete (S-13)
- [ ] Conforms to the design and ADRs: ADR-0005, 0011 and 0013 are followed; design sections 5 and 7 deviate in S-13
- [x] Conventions (`docs/conventions.md`): `BigDecimal` only, Problem Details, validation at the boundary and in the domain
- [x] Security areas reviewed:
  - **Input validation:** key, identifier, amount and currency are checked at the boundary by whole-value patterns. `DepositKey`, `AccountId`, `Money` and `Deposit` enforce the
    rules again, including zero. Signs, exponents, spaces, non-ASCII digits and a repeated key header are rejected and tested. The gap is the document around the fields (S-13, S-14).
  - **Money precision:** the amount goes from text to `BigDecimal`, never through a `double`, also for JSON numbers (tested with 20 digits). Nothing is rounded.
  - **Concurrency and double crediting:** `computeIfAbsent` holds the key while the balance changes through the atomic `update`. Lock order is always key, then account, and the
    account change calls no repository, so there is no deadlock. If the operation throws, neither balance nor key is stored. Simultaneous copies, one key on two accounts and
    a copy of a failing deposit are tested. The JVM-level window after the balance change is accepted in ADR-0013.
  - **Information disclosure:** every `detail` is fixed text. The `422` does not reveal the original account or amount. The success response is `no-store`.
  - **Resource use:** exponents cannot expand. `String` map keys keep colliding hashes fast. Rejected and repeated deposits store nothing.
  - **Logging and injection:** new exception messages are fixed, and no log statement includes the key, amount or body. The body binds to a two-field record, so mass assignment is not possible.
  - **Dependencies and configuration:** `pom.xml` is unchanged and there are no secrets. Turning the probe groups off is safe. No dependency scan output was provided, so no CVE check was done.

## Resolved from previous iteration

FEAT-001 findings, checked as the brief asks:

| ID | Status |
|---|---|
| S-7 (null response when committed) | **Resolved.** `handleExceptionInternal` checks for `null` and still logs a 5xx. Test: `shouldReturnNullButLog_when5xxAndResponseCommitted`. |
| S-8 (health filter) | **Partly resolved.** Probe groups are now off and tested (`HealthProbesDisabledTest`). The path variants stay deferred by the approved design; nothing leaks. |
| S-9 (exponents and huge amounts in `Money`) | **Resolved.** The boundary pattern refuses exponents, and `Money` refuses a negative scale before `setScale`. Input length is bounded by the body limit that the human approved. |
| S-10 (false `200` on a disconnect-like error) | **Resolved.** `null` is returned only when the response is committed and the exception is a disconnect; otherwise `500` and an ERROR log. Both cases are tested. |
| S-11 (no access control) | Open, accepted (BR-12). Continued as S-16. |
| S-12 (`save` allows lost updates) | **Resolved for deposit.** A search of `src/main` finds no call to `save`; `DepositServiceTest` verifies it is never called. The method stays on the port, so check again in FEAT-003. |
