# FEAT-002: Deposit

- **Author:** Business Analyst agent (product-owner)
- **Status:** Approved (G1, 2026-12-23, by the human)
- **Issue:** #8
- **Date:** 2026-12-23

## User story

As a **customer of the bank**,
I want **to deposit an amount of money into an existing account identified by its identifier**,
so that **the account balance includes the money I paid in and I can use it later**.

Rules are defined in `docs/requirements/business-rules.md` and referenced here by ID.

Constraint for the Principal Engineer (from the request, not designed here): a deposit REST API, one of the REST APIs in a Spring Boot microservice architecture, in Java.

## Business rules

| ID | Rule |
|---|---|
| BR-1 | Unknown account: reported as not found (see business-rules.md) |
| BR-2 | Identifier format and case-sensitivity (see business-rules.md) |
| BR-5 | Generic explanation for unexpected problems and requests that cannot be understood (see business-rules.md) |
| BR-7 | Balance equals the net of accepted deposits and withdrawals (see business-rules.md) |
| BR-8 | A rejected deposit leaves the balance unchanged and is reported as rejected (see business-rules.md) |
| BR-9 | Currency EUR is required; amounts may be sent with up to 2 decimal places and are shown with exactly 2 (see business-rules.md) |
| BR-10 | An amount with more than 2 decimal places is rejected, never rounded (see business-rules.md) |
| BR-11 | The service starts with a fixed set of sample accounts; accounts cannot be created (see business-rules.md) |
| BR-12 | No authentication or ownership check; known limitation (see business-rules.md) |
| BR-14 | A deposit amount must be strictly greater than zero; zero, negative and non-numeric amounts are rejected (see business-rules.md) |
| BR-15 | No maximum amount for a single deposit (see business-rules.md) |
| BR-18 | An accepted deposit reports the account identifier and the new balance, with no transaction reference (see business-rules.md) |
| BR-19 | The caller sends a unique key with a deposit; a repeat of the same deposit is not counted again (see business-rules.md) |
| BR-20 | The key is mandatory: 1 to 64 letters, digits and hyphens, case-sensitive (see business-rules.md) |
| BR-21 | A repeat receives the same confirmation as the original deposit (see business-rules.md) |
| BR-22 | A used key with a different amount or account is rejected as conflicting reuse; one key means one deposit across all accounts (see business-rules.md) |
| BR-23 | Only an accepted deposit uses up its key; used keys are remembered as long as balances are (see business-rules.md) |

Sample accounts used by the ACs below (the same illustrative data as FEAT-001): `ACC-0` balance 0.00 EUR, `ACC-1` balance 100.00 EUR, `ACC-2` balance 250.50 EUR. Each AC starts from these balances, with no key used yet.

Unless an AC says otherwise, each deposit in it is sent with a valid, unused key.

## Acceptance criteria

Each AC must be testable and is referenced by ID in at least one acceptance test.

### AC-1: An accepted deposit increases the balance and is confirmed (BR-7, BR-18, BR-9)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits 50.25 EUR into `ACC-1`
- **Then** the deposit is accepted, the confirmation states the account identifier `ACC-1` and the new balance 150.25 EUR with no transaction reference, and a balance check of `ACC-1` reports 150.25 EUR

### AC-2: A deposit into an empty account (BR-7, BR-11)
- **Given** the sample account `ACC-0` has a balance of 0.00 EUR
- **When** a client deposits 20.00 EUR into `ACC-0`
- **Then** the deposit is accepted and a balance check of `ACC-0` reports 20.00 EUR

### AC-3: The smallest amount is accepted (BR-14, BR-9)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits 0.01 EUR into `ACC-1`
- **Then** the deposit is accepted and the balance is 100.01 EUR

### AC-4: A very large deposit is accepted (BR-15)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits 1000000000.00 EUR into `ACC-1`
- **Then** the deposit is accepted and the balance is exactly 1000000100.00 EUR

### AC-5: A deposit affects only the requested account (BR-7)
- **Given** account `ACC-1` has 100.00 EUR and account `ACC-2` has 250.50 EUR
- **When** a client deposits 10.00 EUR into `ACC-1`
- **Then** the balance of `ACC-2` is still 250.50 EUR

### AC-6: Equal deposits with different keys both count (BR-7, BR-19)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits 10.00 EUR into `ACC-1` and then 10.00 EUR again, each time with a different key
- **Then** both deposits are accepted and the balance of `ACC-1` is 120.00 EUR

### AC-7: Two simultaneous deposits both count (BR-7)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** two clients deposit 10.00 EUR and 25.00 EUR into `ACC-1` at the same moment, each with its own key
- **Then** both are accepted and the balance of `ACC-1` is 135.00 EUR

### AC-8: Any client can deposit without credentials (BR-12)
- **Given** account `ACC-2` exists and the client provides no credentials or proof of ownership
- **When** the client deposits 5.00 EUR into `ACC-2`
- **Then** the deposit is accepted and the balance is 255.50 EUR

### AC-9: A zero amount is rejected (BR-14, BR-8)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits 0.00 EUR into `ACC-1`
- **Then** the deposit is rejected and the balance is still 100.00 EUR

### AC-10: A negative amount is rejected (BR-14, BR-8)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits -10.00 EUR into `ACC-1`
- **Then** the deposit is rejected and the balance is still 100.00 EUR

### AC-11: A non-numeric amount is rejected (BR-14, BR-8)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits the amount "ten" into `ACC-1`
- **Then** the deposit is rejected and the balance is still 100.00 EUR

### AC-12: A missing amount is rejected (BR-14, BR-8)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client requests a deposit into `ACC-1` without an amount
- **Then** the deposit is rejected and the balance is still 100.00 EUR

### AC-13: More than 2 decimal places is rejected, not rounded (BR-10, BR-8)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits 10.005 EUR into `ACC-1`
- **Then** the deposit is rejected and the balance is still 100.00 EUR

### AC-14: A currency other than EUR is rejected (BR-9, BR-8)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits an amount of 10.00 stated in USD into `ACC-1`
- **Then** the deposit is rejected, nothing is converted, and the balance is still 100.00 EUR

### AC-15: A missing currency is rejected (BR-9, BR-8)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits an amount of 10.00 into `ACC-1` without stating a currency
- **Then** the deposit is rejected and the balance is still 100.00 EUR

### AC-16: A deposit to an unknown account is reported as not found (BR-1, BR-8)
- **Given** no account with identifier `NOPE` exists
- **When** a client deposits 10.00 EUR into `NOPE`
- **Then** the service reports that the account was not found, and no account is created and no balance changes

### AC-17: An identifier differing only in letter case is a different account (BR-2, BR-1)
- **Given** account `ACC-1` has a balance of 100.00 EUR and no account `acc-1` exists
- **When** a client deposits 10.00 EUR into `acc-1`
- **Then** the service reports that the account was not found and the balance of `ACC-1` is still 100.00 EUR

### AC-18: An identifier in an invalid format is rejected (BR-2, BR-8)
- **Given** an identifier containing a disallowed character (for example `AC_1`)
- **When** a client deposits 10.00 EUR using that identifier
- **Then** the deposit is rejected as an invalid identifier, a different outcome from "not found", and no balance changes

### AC-19: A request that cannot be understood is rejected generically (BR-5, BR-8)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client sends a deposit request for `ACC-1` whose content is garbled and cannot be read
- **Then** the deposit is rejected with a clear, generic explanation without internal details, and the balance is still 100.00 EUR

### AC-20: An unexpected failure does not leak internals (BR-5, BR-8)
- **Given** account `ACC-1` has 100.00 EUR and an unexpected internal failure occurs while a deposit is being processed
- **When** a client deposits 10.00 EUR into `ACC-1`
- **Then** the service reports an unexpected error in a generic message with no internal details, and the balance is still 100.00 EUR

### AC-21: An amount with fewer than 2 decimal places is accepted (BR-9)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits an amount written as 10 and then an amount written as 10.5, both in EUR, into `ACC-1`
- **Then** both are accepted and the new balances are reported as 110.00 EUR and then 120.50 EUR

### AC-22: A deposit without a key is rejected (BR-20, BR-8)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits 10.00 EUR into `ACC-1` without a key
- **Then** the deposit is rejected and the balance is still 100.00 EUR

### AC-23: A key in an invalid format is rejected (BR-20, BR-8)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits 10.00 EUR into `ACC-1` with a key that is empty, is longer than 64 characters, or contains a disallowed character (for example `K_1`)
- **Then** the deposit is rejected and the balance is still 100.00 EUR

### AC-24: A key of 64 characters is accepted (BR-20)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** a client deposits 10.00 EUR into `ACC-1` with a key of exactly 64 letters, digits and hyphens
- **Then** the deposit is accepted and the balance is 110.00 EUR

### AC-25: Keys differing only in letter case are different keys (BR-20, BR-19)
- **Given** a deposit of 10.00 EUR into `ACC-1` with key `KEY-A` has been accepted
- **When** a client deposits 10.00 EUR into `ACC-1` with key `key-a`
- **Then** the deposit is accepted and the balance of `ACC-1` is 120.00 EUR

### AC-26: A repeat returns the original confirmation and is not counted again (BR-19, BR-21, BR-23, BR-7)
- **Given** a deposit of 10.00 EUR into `ACC-1` with key `KEY-A` was accepted and confirmed with a balance of 110.00 EUR, and a later deposit of 25.00 EUR with another key has raised the balance to 135.00 EUR
- **When** the client sends the first deposit again with key `KEY-A`, however long afterwards, while the service has kept running
- **Then** the client receives the same confirmation as the first time (accepted, `ACC-1`, 110.00 EUR) and the balance of `ACC-1` is still 135.00 EUR

### AC-27: The same amount written differently is still a repeat (BR-22, BR-21, BR-9)
- **Given** a deposit of an amount written as 10 into `ACC-1` with key `KEY-A` has been accepted
- **When** the client sends a deposit of 10.00 EUR into `ACC-1` with key `KEY-A`
- **Then** it is treated as a repeat: the client receives the original confirmation and the balance of `ACC-1` is still 110.00 EUR

### AC-28: Simultaneous copies of one deposit count once (BR-19, BR-21, BR-7)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** the same deposit of 10.00 EUR with the same key is sent twice at the same moment
- **Then** the deposit counts once, both copies receive the same confirmation with 110.00 EUR, and the balance of `ACC-1` is 110.00 EUR

### AC-29: A used key with a different amount is rejected (BR-22, BR-8)
- **Given** a deposit of 10.00 EUR into `ACC-1` with key `KEY-A` has been accepted
- **When** a client deposits 20.00 EUR into `ACC-1` with key `KEY-A`
- **Then** the deposit is rejected as a conflicting reuse of the key and the balance of `ACC-1` is still 110.00 EUR

### AC-30: A used key with a different account is rejected (BR-22, BR-8)
- **Given** a deposit of 10.00 EUR into `ACC-1` with key `KEY-A` has been accepted
- **When** a client deposits 10.00 EUR into `ACC-2` with key `KEY-A`
- **Then** the deposit is rejected as a conflicting reuse of the key, the balance of `ACC-2` is still 250.50 EUR and the balance of `ACC-1` is still 110.00 EUR

### AC-31: Simultaneous different deposits with one key: only one is accepted (BR-22, BR-8)
- **Given** account `ACC-1` has a balance of 100.00 EUR
- **When** deposits of 10.00 EUR and 25.00 EUR into `ACC-1`, both with key `KEY-A`, are sent at the same moment
- **Then** exactly one is accepted, the other is rejected as a conflicting reuse of the key, and the balance of `ACC-1` reflects only the accepted one

### AC-32: A rejected deposit does not use up its key (BR-23)
- **Given** a deposit of 0.00 EUR into `ACC-1` with key `KEY-A` has been rejected
- **When** a client deposits 10.00 EUR into `ACC-1` with key `KEY-A`
- **Then** the deposit is accepted and the balance of `ACC-1` is 110.00 EUR

### AC-33: A failed deposit does not use up its key (BR-23)
- **Given** a deposit of 10.00 EUR into `ACC-1` with key `KEY-A` has failed with an unexpected error, and the cause of the failure is gone
- **When** the client sends the same deposit again with key `KEY-A`
- **Then** the deposit is accepted and the balance of `ACC-1` is 110.00 EUR

### AC-34: A restart forgets used keys together with balances (BR-23, BR-11)
- **Given** a deposit of 10.00 EUR into `ACC-1` with key `KEY-A` was accepted, and the service has since been restarted
- **When** a client deposits 10.00 EUR into `ACC-1` with key `KEY-A`
- **Then** it is treated as a new deposit: it is accepted and the balance of `ACC-1` is 110.00 EUR (the sample balance of 100.00 EUR plus this deposit)

## Out of scope

- Withdrawal (FEAT-003), transfers, and transaction history or statements.
- Transaction references and receipts (BR-18).
- Creating, closing or listing accounts (BR-11).
- Currencies other than EUR and currency conversion.
- Authentication, ownership checks and rate limiting (known limitation, BR-12).
- Cancelling or reversing a deposit.
- Keeping balances or used keys across a service restart (BR-23).
- Which reason is reported when one request has several faults at once; it is rejected either way and no balance changes.

## Open questions

Items put to the human. **The story cannot pass G1 while any question here is unanswered.** All are answered.

| # | Question | Answer (human) |
|---|---|---|
| Q10 | What is the customer told when a deposit is accepted? Recommendation: confirmation with the account identifier and the new balance (EUR, 2 decimal places); no transaction reference or receipt, since history is out of scope. | "Account and new balance (Recommended)": account identifier and new balance in EUR with 2 decimals, no transaction reference. (BR-18) |
| Q11 | If the same deposit is sent twice (for example a retry after no answer was received), is it counted twice? Recommendation: yes, every accepted request is a separate deposit; duplicate detection is not provided in this phase and is recorded as a known limitation, to be addressed before any real use. | "No, detect duplicates": the caller sends a unique key and a repeat is not counted again. This differs from the recommendation. (BR-19) |
| Q12 | Is an amount with fewer than 2 decimal places (10 or 10.5) accepted? BR-9 says "exactly 2 decimal places", but the earlier answer (Q2) only decided what happens to more. Recommendation: accept it, read as 10.00 and 10.50, because no value is changed; amounts shown back always have 2 places. | "Yes, accept them (Recommended)": 10 is read as 10.00 and 10.5 as 10.50. (BR-9) |
| - | Reading of BR-9: is a deposit that does not name a currency rejected? | "Yes, EUR is required (Recommended)": a deposit without a currency, or with another one, is rejected; AC-14 and AC-15 stand. (BR-9) |
| Q13 | Must every deposit carry a key, and what may a key look like? Recommendation: yes, a deposit without a key is rejected, because otherwise a retry could still count twice; a key has the same format as an account identifier (1 to 64 letters, digits and hyphens, case-sensitive) and any other key is rejected. | "Yes, mandatory (Recommended)": a deposit without a key is rejected; same format as an account identifier (1-64 letters, digits, hyphens, case-sensitive). (BR-20) |
| Q14 | What is the caller told when an accepted deposit is repeated? Recommendation: the same confirmation as the first time (accepted, account identifier, and the balance as it was right after that deposit, even if the balance has changed since), so that a retry gets the answer it missed. | "Original confirmation (Recommended)": same answer as the first time, with the balance as it was right after that deposit, even if it has changed since. (BR-21) |
| Q15 | What happens if a key already used by an accepted deposit is sent with a different amount or a different account? Recommendation: it is rejected and reported as a conflicting reuse of the key, and no balance changes; a key therefore identifies one deposit across all accounts. 10 and 10.00 count as the same amount. | "Reject it (Recommended)": a used key with a different amount or account is rejected as conflicting reuse, no balance changes; one key means one deposit across all accounts; 10 and 10.00 are the same amount. (BR-22) |
| Q16 | Is a key used up by a deposit that was rejected or failed unexpectedly? Recommendation: no, only an accepted deposit uses up its key; a later request with that key is treated as new, so it can be corrected or retried. | "Accept both (Recommended)" (asked together with Q17): only an accepted deposit uses up its key, so after a rejected or failed one the key can be reused. (BR-23) |
| Q17 | How long is a used key remembered? Recommendation: with no expiry, for as long as the service keeps the balances; if the service restarts and balances start again from the sample accounts, used keys are forgotten too. | "Accept both (Recommended)" (asked together with Q16): keys never expire while the service runs and are remembered as long as balances are, so both reset on restart. (BR-23) |

## Glossary additions

| Term | Meaning |
|---|---|
| Deposit | A request to add a positive amount of money to one existing account; it is either accepted in full or rejected with no effect. |
| Accepted deposit | A deposit that has been added to the account balance and confirmed to the client. |
| Deposit key | A unique value the caller chooses for one deposit and sends again when repeating it. |
| Repeat | A deposit request that sends a previously accepted deposit again with the same key, account and amount; it adds no money. |
| Conflicting reuse | A deposit request that sends an already used key with a different account or amount; it is rejected. |
