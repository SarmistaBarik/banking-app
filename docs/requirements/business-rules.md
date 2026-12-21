# Business rules (Phase 6: balance, deposit, withdraw)

- **Owner:** Product Owner agent
- **Status:** Awaiting approval (G1, with FEAT-001)
- **Date:** 2026-12-21

Stories reference these rules by ID and do not copy them. Rules BR-1 to BR-5 come from the accepted FEAT-000 story.
Rules BR-6 to BR-9 restate what the three feature requests already imply. BR-9 to BR-17 incorporate the human's
answers Q1 to Q9 (all "Accept", 2026-12-21). Anything not yet decided by the human would be listed under
"Open questions" and is **not** a rule until answered.

## Rules

| ID | Rule | Source |
|---|---|---|
| BR-1 | A request for an account identifier that does not belong to any account is reported as "not found". It is never reported as a service failure and never returns or affects another account. | FEAT-000 |
| BR-2 | An account identifier is 1 to 64 characters of letters, digits and hyphens. A request with an identifier that breaks this format is rejected as invalid, which is a different outcome from "not found". Identifiers are case-sensitive (`acc-1` and `ACC-1` are different accounts). | FEAT-000 |
| BR-3 | The service reports its own health and discloses nothing beyond whether it is up. | FEAT-000 |
| BR-4 | An account lookup returns only the identifier and changes nothing. | FEAT-000 |
| BR-5 | When something unexpected goes wrong, or a request cannot be understood, the customer receives a clear, generic explanation that never exposes internal details. | FEAT-000 |
| BR-6 | Checking a balance is read-only. It reports the current balance of exactly the requested account and changes nothing, so repeating it gives the same answer until a deposit or withdrawal occurs. | FEAT-001 |
| BR-7 | The balance of an account always equals the net of all deposits and withdrawals that were accepted for it (plus its opening balance, see BR-11). Nothing else changes it. | FEAT-001/002/003 |
| BR-8 | A deposit or withdrawal that is rejected, for any reason, leaves the account balance exactly as it was and is reported to the customer as rejected. | FEAT-002/003 |
| BR-9 | Every monetary amount shown to or accepted from a customer is stated with its currency, which is always EUR, and with exactly 2 decimal places (e.g. 0.00). There is a single currency and no conversion. | FEAT-001/002/003 (Q1, Q2) |
| BR-10 | An amount accepted from a customer with more than 2 decimal places is rejected, never rounded. | FEAT-002/003 (Q2) |
| BR-11 | Accounts cannot be created through the service in this phase. The service starts with a small fixed set of sample accounts, some with a zero balance and some with a positive balance. Account creation is a later, separate feature. | FEAT-001/002/003 (Q3) |
| BR-12 | There is no authentication or ownership check in this phase: any client may use any account. This is a known limitation, to be addressed by a later feature before any real use. | FEAT-001/002/003 (Q4) |
| BR-13 | A balance never goes below zero (no overdraft). | FEAT-003 (Q5) |
| BR-14 | A deposit or withdrawal amount must be strictly greater than zero. Zero, negative and non-numeric amounts are rejected. | FEAT-002/003 (Q6) |
| BR-15 | There is no maximum amount for a single deposit. | FEAT-002 (Q7) |
| BR-16 | There is no maximum amount for a single withdrawal and no daily limit; the only limit is the available balance (BR-13). | FEAT-003 (Q8) |
| BR-17 | Withdrawing exactly the full balance is allowed and leaves the balance at zero. | FEAT-003 (Q9) |

## Open questions

All questions were answered "Accept" by the human on 2026-12-21, meaning the Product Owner's recommendation was adopted. Each answer is now a rule (see the BR column below). No unanswered questions remain.

| # | Question | Needed by | Answer (human) | Rule |
|---|---|---|---|---|
| Q1 | Currency: does the service handle one currency or several? | 001, 002, 003 | Accept: a single currency (EUR), stated with every amount, no conversion. | BR-9 |
| Q2 | Amount precision and rounding: how many decimal places, and what happens to more? | 001, 002, 003 | Accept: exactly 2 decimal places; balances always shown with 2 places; amounts with more places are rejected, never rounded. | BR-9, BR-10 |
| Q3 | How do accounts come to exist, and what is the opening balance? | 001, 002, 003 | Accept: account creation is a later feature; for Phase 6 the service starts with a small fixed set of sample accounts (some zero, some positive). | BR-11 |
| Q4 | Who may see a balance (security finding S-2 of FEAT-000)? | 001 (and 002, 003) | Accept: no authentication or ownership checks for this kata, recorded as a known limitation, with a later feature before any real use. | BR-12 |
| Q5 | Overdraft: may a balance ever go below zero? | 003 | Accept: no, a balance never goes below zero. | BR-13 |
| Q6 | What amounts are valid for a deposit or withdrawal? | 002, 003 | Accept: only amounts strictly greater than zero; zero, negative and non-numeric amounts are rejected. | BR-14 |
| Q7 | Is there a maximum amount for a single deposit? | 002 | Accept: no maximum single deposit. | BR-15 |
| Q8 | Is there a maximum for a single withdrawal or a daily limit? | 003 | Accept: no withdrawal maximum beyond the available balance. | BR-16 |
| Q9 | Withdrawing the exact full balance: allowed? | 003 | Accept: allowed, leaving zero. | BR-17 |
