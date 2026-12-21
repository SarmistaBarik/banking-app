# FEAT-000: Walking skeleton (account identity lookup and service health)

- **Author:** Product Owner agent
- **Status:** Approved (G1, 2026-12-21, by the human)
- **Date:** 2026-12-21

## User story

As a **bank operator and future client of the banking service**,
I want **to look up an existing account by its identifier, and to see whether the service is healthy**,
so that **we can prove the service runs end to end and answers predictably, including for unknown or malformed identifiers, before any money-related behaviour is built on top of it**.

This item is deliberately small and carries no money logic. Its value is a trustworthy, safely behaving service that later features (balance, deposit, withdraw) can extend.

## Business rules

| ID | Rule |
|---|---|
| BR-1 | A lookup for an account identifier that does not belong to any account is reported as "not found". It is never reported as a failure of the service and never returns another account. |
| BR-2 | An account identifier is 1 to 64 characters long and contains only letters, digits and hyphens. A lookup using an identifier that breaks this format is rejected as invalid, and is distinguished from "not found". Identifiers are case-sensitive: they match exactly, so identifiers that differ only in letter case (for example `acc-1` and `ACC-1`) are different accounts. |
| BR-3 | The service reports its own health, and the report discloses nothing beyond whether the service is up. |
| BR-4 | A lookup returns only the identity of the account (its identifier). It returns no balance and no monetary information, and it changes nothing. |
| BR-5 | When something unexpected goes wrong, or a request cannot be understood, the customer receives a clear, generic explanation. It never exposes internal details such as technical error text or internal names. |

## Acceptance criteria

Each AC must be testable and is referenced by ID in at least one acceptance test.

### AC-1: Service starts and accepts requests
- **Given** the service is started with its default configuration
- **When** startup completes
- **Then** the service finishes starting without error and accepts requests from clients

### AC-2: Health reports the service is up (BR-3)
- **Given** the service is running
- **When** a client asks for the service health
- **Then** the answer states that the service is up and contains no further details about its inner workings

### AC-3: No other operational information is available (BR-3)
- **Given** the service is running
- **When** a client asks for any operational information other than health (for example environment settings)
- **Then** the service reports that it does not exist and discloses none of that information

### AC-4: Existing account is returned (BR-4)
- **Given** an account with identifier `ACC-1` exists
- **When** a client looks up account `ACC-1`
- **Then** the service returns the identifier `ACC-1` and nothing else about the account

### AC-5: Lookup returns no monetary information (BR-4)
- **Given** an account with identifier `ACC-1` exists
- **When** a client looks up account `ACC-1`
- **Then** the answer contains no balance, amount or currency information

### AC-6: Lookup changes nothing (BR-4)
- **Given** an account with identifier `ACC-1` exists
- **When** a client looks up account `ACC-1` more than once
- **Then** every answer is the same and the account is unchanged

### AC-7: Unknown account is reported as not found (BR-1)
- **Given** no account with identifier `NOPE` exists
- **When** a client looks up account `NOPE`
- **Then** the service reports that the account was not found, in a clear generic message that includes no internal details

### AC-8: Identifier that is too long is rejected (BR-2)
- **Given** an identifier of 65 characters, all letters
- **When** a client looks up an account using that identifier
- **Then** the service rejects the request as an invalid identifier, which is a different outcome from "not found"

### AC-9: Identifier with disallowed characters is rejected (BR-2)
- **Given** an identifier containing a character that is not a letter, digit or hyphen (for example `AC_1`)
- **When** a client looks up an account using that identifier
- **Then** the service rejects the request as an invalid identifier, which is a different outcome from "not found"

### AC-10: Identifier at the maximum length is accepted (BR-2)
- **Given** an account exists whose identifier is exactly 64 characters of letters, digits and hyphens
- **When** a client looks up that account
- **Then** the service returns that identifier

### AC-11: Single-character identifier is accepted (BR-2)
- **Given** an account exists whose identifier is the single character `7`
- **When** a client looks up that account
- **Then** the service returns that identifier

### AC-12: Unknown address or unsupported action is reported clearly (BR-5)
- **Given** the service is running
- **When** a client asks for something the service does not offer, or tries to perform an action on an account that is not supported (for example, trying to remove account `ACC-1`)
- **Then** the service reports respectively that the thing does not exist or that the action is not supported, in a clear generic message that includes no internal details

### AC-13: Unexpected failure does not leak internals (BR-5)
- **Given** an unexpected internal failure occurs while handling an account lookup
- **When** a client looks up account `ACC-1`
- **Then** the service reports that an unexpected error occurred, in a generic message that contains no technical error text, internal names or diagnostic traces

### AC-14: Identifiers differing only in letter case are different accounts (BR-2, BR-1)
- **Given** an account with identifier `ACC-1` exists and no account with identifier `acc-1` exists
- **When** a client looks up account `acc-1`
- **Then** the service reports that the account was not found, and does not return account `ACC-1`

## Out of scope

- Phase 6 behaviour: checking a balance, deposit, withdrawal, any representation of money, and rules about amounts, precision or currency.
- Creating or provisioning accounts. No way to add accounts is offered by this item, and the service starts with no accounts, so every lookup in a freshly started service reports "not found" until a later feature adds accounts.
- Authentication and authorisation: any client may use the service. This is deliberate for this item (see Q4).
- Any operational information beyond health.
- Browser-access rules, transport encryption, rate limiting, databases, and deployment concerns.

## Open questions

Unresolved items for the human. **The story cannot pass G1 while any question here is unanswered.**

| # | Question | Answer (human) |
|---|---|---|
| Q1 | Slice: which neutral capability should the skeleton deliver? Recommended: read-only lookup of an existing account's identity only (no balance, no money, no account creation). | approved (to the recommendation: read-only lookup of an existing account's identity only; no balance, no money, no account creation) |
| Q2 | Identifier format: what are the rules for an account identifier? Recommended: 1 to 64 characters, letters, digits and hyphens only. | approved (to the recommendation: an account identifier is 1 to 64 characters, letters, digits and hyphens only) |
| Q3 | Business rules: which rules does this item carry? Recommended: BR-1 an unknown identifier is reported as not found; BR-2 the identifier format above; BR-3 the service reports its health. | approved (to the recommendation: BR-1 unknown identifier reported as not found; BR-2 the identifier format; BR-3 the service reports its health). The Product Owner added BR-4 and BR-5 as restatements of the approved scope (identity only; no leakage of internals), for the human to confirm at G1. |
| Q4 | Security: are authentication and authorisation in scope? Recommended: explicitly out of scope for this item. | approved (to the recommendation: authentication and authorisation are explicitly out of scope for this item) |
| Q5 | Are account identifiers case-sensitive? For example, are `acc-1` and `ACC-1` the same account or two different accounts? The approved format allows upper and lower case letters but does not say. | "Case-sensitive (Recommended)": identifiers match exactly; 'acc-1' and 'ACC-1' are different accounts. |

## Glossary additions

| Term | Meaning |
|---|---|
| Account | A customer's bank account, known to the service by its identifier. In this item an account has an identity only; it has no balance yet. |
| Account identifier | The unique label of an account: 1 to 64 characters, letters, digits and hyphens only. Case-sensitive: `acc-1` and `ACC-1` are different identifiers. |
| Account lookup | A read-only request that returns the identifier of an existing account, or reports that it does not exist. |
| Not found | The outcome when an identifier is valid but no account has it. Different from "invalid identifier". |
| Invalid identifier | The outcome when an identifier breaks the format rule. Different from "not found". |
| Service health | A simple statement of whether the service is up, with no internal details. |
