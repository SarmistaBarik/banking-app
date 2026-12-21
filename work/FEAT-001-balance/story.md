# FEAT-001: Check balance

- **Author:** Product Owner agent
- **Status:** Approved (G1, 2026-12-21, by the human)
- **Date:** 2026-12-21

## User story

As a **customer of the bank**,
I want **to check the current balance of an existing account by its identifier**,
so that **I know how much money is in the account before I deposit or withdraw**.

Rules are defined in `docs/requirements/business-rules.md` and referenced here by ID.

## Business rules

| ID | Rule |
|---|---|
| BR-1 | Unknown account: reported as not found (see business-rules.md) |
| BR-2 | Identifier format and case-sensitivity (see business-rules.md) |
| BR-5 | Generic explanation for unexpected problems (see business-rules.md) |
| BR-6 | Checking a balance is read-only and reports the requested account only (see business-rules.md) |
| BR-7 | Balance equals the net of accepted deposits and withdrawals (see business-rules.md) |
| BR-9 | Amounts are stated in EUR with exactly 2 decimal places (see business-rules.md) |
| BR-11 | The service starts with a fixed set of sample accounts; accounts cannot be created (see business-rules.md) |
| BR-12 | No authentication or ownership check; known limitation (see business-rules.md) |

Sample accounts assumed by the ACs below (illustrative data for this kata, not a policy): `ACC-0` balance 0.00 EUR, `ACC-1` balance 100.00 EUR, `ACC-2` balance 250.50 EUR.

## Acceptance criteria

Each AC must be testable and is referenced by ID in at least one acceptance test.

### AC-1: Balance of an existing account is returned (BR-6)
- **Given** the sample account `ACC-1` exists with a balance of 100.00
- **When** a client checks the balance of `ACC-1`
- **Then** the service reports the balance 100.00 for account `ACC-1`

### AC-2: Balance is stated in EUR with 2 decimal places (BR-9)
- **Given** the sample account `ACC-1` exists with a balance of 100.00
- **When** a client checks the balance of `ACC-1`
- **Then** the amount is stated as 100.00 together with the currency EUR

### AC-3: A zero balance is reported as 0.00 EUR (BR-6, BR-9)
- **Given** the sample account `ACC-0` exists with a balance of zero
- **When** a client checks the balance of `ACC-0`
- **Then** the service reports a balance of 0.00 EUR (not "not found" and not an error)

### AC-13: The service starts with the fixed sample accounts (BR-11)
- **Given** the service has just started and nothing else has happened
- **When** a client checks the balance of each of `ACC-0`, `ACC-1` and `ACC-2`
- **Then** the service reports 0.00 EUR, 100.00 EUR and 250.50 EUR respectively

### AC-14: Any client can check any account without credentials (BR-12)
- **Given** the sample account `ACC-2` exists and the client provides no credentials or proof of ownership
- **When** the client checks the balance of `ACC-2`
- **Then** the service reports the balance 250.50 EUR

### AC-4: Only the requested account's balance is returned (BR-6, BR-1)
- **Given** the sample accounts `ACC-1` with balance 100.00 and `ACC-2` with balance 250.50 both exist
- **When** a client checks the balance of `ACC-1`
- **Then** the answer concerns `ACC-1` only and contains no information about `ACC-2`

### AC-5: Checking a balance changes nothing (BR-6)
- **Given** an account `ACC-1` exists with a balance of 100.00
- **When** a client checks the balance of `ACC-1` several times in a row
- **Then** every answer is the same and the balance is still 100.00

### AC-6: Balance reflects accepted deposits and withdrawals (BR-7)
- **Given** an account `ACC-1` whose balance is 100.00, after which a deposit of 50.00 and a withdrawal of 30.00 were accepted
- **When** a client checks the balance of `ACC-1`
- **Then** the service reports 120.00

### AC-7: Unknown account is reported as not found (BR-1)
- **Given** no account with identifier `NOPE` exists
- **When** a client checks the balance of `NOPE`
- **Then** the service reports that the account was not found, in a clear generic message, and states no balance

### AC-8: Identifier differing only in letter case is a different account (BR-2, BR-1)
- **Given** account `ACC-1` exists and no account `acc-1` exists
- **When** a client checks the balance of `acc-1`
- **Then** the service reports that the account was not found and does not return the balance of `ACC-1`

### AC-9: Identifier that is too long is rejected (BR-2)
- **Given** an identifier of 65 characters, all letters
- **When** a client checks the balance using that identifier
- **Then** the service rejects the request as an invalid identifier, a different outcome from "not found", and states no balance

### AC-10: Identifier with disallowed characters is rejected (BR-2)
- **Given** an identifier containing a character that is not a letter, digit or hyphen (for example `AC_1`)
- **When** a client checks the balance using that identifier
- **Then** the service rejects the request as an invalid identifier, a different outcome from "not found", and states no balance

### AC-11: A 64-character identifier is valid in format (BR-2, BR-1, BR-11)
- **Given** no sample account has an identifier of exactly 64 characters of letters, digits and hyphens
- **When** a client checks the balance using such a 64-character identifier
- **Then** the service reports that the account was not found (not "invalid identifier") and states no balance

### AC-12: Unexpected failure does not leak internals (BR-5)
- **Given** an unexpected internal failure occurs while a balance is being checked
- **When** a client checks the balance of `ACC-1`
- **Then** the service reports that an unexpected error occurred, in a generic message with no technical error text, internal names or diagnostic traces, and states no balance

## Out of scope

- Deposit (FEAT-002) and withdrawal (FEAT-003).
- Creating accounts, closing accounts, listing accounts, transaction history or statements.
- Currency conversion and multiple balances per account.
- Authentication, ownership checks and rate limiting (known limitation, BR-12; a later feature before any real use).

## Open questions

All questions answered by the human on 2026-12-21. IDs match `docs/requirements/business-rules.md`.

| # | Question | Answer (human) |
|---|---|---|
| Q1 | Currency: one currency for the whole service or several? | Accept: single currency EUR, shown with every amount, no conversion (BR-9). |
| Q2 | Amount precision and rounding: how many decimal places, and what happens to more? | Accept: exactly 2 decimal places; balances always shown with 2 places; amounts with more places are rejected, never rounded (BR-9, BR-10). |
| Q3 | How do accounts come to exist and what is the opening balance? | Accept: account creation is a later feature; for Phase 6 the service starts with a small fixed set of sample accounts, some zero, some positive (BR-11). |
| Q4 | Who may see a balance (security finding S-2 of FEAT-000)? | Accept: no authentication or ownership checks for this kata, recorded as a known limitation, with a later feature before any real use (BR-12). |

## Glossary additions

| Term | Meaning |
|---|---|
| Balance | The amount of money currently held in an account, equal to its opening balance plus accepted deposits minus accepted withdrawals. |
| Balance check | A read-only request that reports the current balance of one existing account, or reports that the account does not exist or the identifier is invalid. |
