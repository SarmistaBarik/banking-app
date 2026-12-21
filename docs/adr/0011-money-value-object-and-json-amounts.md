# ADR-0011: Money value object and string amounts in the API

- **Status:** Accepted (2026-12-21, approved by the human at G2 of FEAT-001)
- **Date:** 2026-12-21
- **Deciders:** Human (project owner), drafted by the Principal Engineer agent (FEAT-001 design)

## Context

FEAT-001 (check balance) is the first feature that shows money. FEAT-002 (deposit) and FEAT-003 (withdraw) will accept and change it.
The business rules fix the policy (`docs/requirements/business-rules.md`):

- BR-9: one currency, EUR, stated with every amount, always exactly 2 decimal places.
- BR-10: an amount with more than 2 decimal places is rejected, never rounded.
- BR-13: a balance never goes below zero. BR-14: deposit and withdrawal amounts are strictly positive.
- BR-15/16: no upper limits.

Conventions §3 require `BigDecimal` inside a `Money` value object but leave its shape open. Two choices affect all three features
and every API client, so they are costly to change later:

1. How `Money` normalises scale and equality inside the domain.
2. How an amount is written in JSON. A JSON number such as `100.00` is usually parsed by clients into a binary double, which
   drops the trailing zeros (`100`) and cannot represent most decimal fractions exactly. That conflicts with BR-9.

## Decision

**Domain.** `com.banking.app.domain.Money` is a `record Money(BigDecimal amount)`:

- The compact constructor rejects `null`, negative values and values with more than 2 decimal places by throwing the domain
  exception `InvalidAmountException` (fixed message, never containing the value). It never rounds.
- Every accepted value is normalised with `setScale(2, RoundingMode.UNNECESSARY)`. Because every instance has scale 2,
  the record's `equals`/`hashCode` (which use `BigDecimal.equals`) agree with numeric equality.
- The currency is the constant `Money.CURRENCY = "EUR"`. There is no currency field and no conversion (BR-9). A second currency
  would need a new ADR.
- Construction from `String` (`Money.of("100.00")`) or `Money.zero()`; never from `double`.
- Arithmetic is exact `BigDecimal` addition and subtraction (`plus`, `minus`). A result below zero violates the invariant and is
  rejected, so no `Money` can ever represent a negative balance (BR-13 holds at the type level as defence in depth).
- No maximum (BR-15/16): `BigDecimal` is unbounded.

**API.** Every monetary amount in a JSON response is a **string** with exactly 2 decimal places, next to a separate `currency`
property, for example `{"amount":"100.00","currency":"EUR"}`. The string is `amount.toPlainString()` (never scientific notation).
The request format for amounts (FEAT-002/003) is decided in those designs; it should use the same string form unless the design
records a reason not to.

## Consequences

- **+** BR-9 is visible on the wire: `"0.00"` and `"100.00"` reach every client exactly as stated, whatever its JSON library does with numbers.
- **+** One type enforces scale, sign and "never round" for all three features; tests target one class.
- **+** Value equality is simple and correct (`Money.of("2.0").equals(Money.of("2.00"))` is `true`).
- **−** Clients must parse a string to compute with the amount. That is the norm for financial APIs and acceptable here.
- **−** `Money` rejects negative values, so a future feature that needs signed amounts (e.g. a ledger of debits) needs a new type or a new ADR.
- **Follow-up:** FEAT-002 decides the request syntax (e.g. a boundary pattern such as `^[0-9]+(\.[0-9]{1,2})?$`) and maps
  `InvalidAmountException` to an HTTP error. FEAT-002's Product Owner should confirm whether `10.500` (trailing zero beyond 2 places)
  counts as "more than 2 decimal places"; this ADR treats it as rejected (strict reading of BR-10).

## Alternatives considered

- **JSON number** (`"amount": 100.00`): idiomatic, but the 2 decimal places are lost in most clients and doubles are inexact. Rejected (BR-9).
- **Minor units as an integer** (`"amountCents": 10000`): exact and compact, but BR-9 states amounts with 2 decimals; clients would
  have to reformat. Rejected for readability in a kata.
- **`java.util.Currency` field or a JSR 354 (Moneta) dependency:** supports many currencies, which BR-9 rules out; a dependency
  for no benefit. Rejected.
- **Allow negative `Money`, enforce BR-13 only in `Account`:** more general, but speculative; the domain has no negative amounts.
