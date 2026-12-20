# ADR-0005: In-memory persistence initially

- **Status:** Accepted
- **Date:** 2026-12-20
- **Deciders:** Human (project owner)

## Context

The service must store accounts and balances. The project's primary goal is learning agentic
development, not database engineering. However, money logic must still be correct, including
under concurrent requests.

## Decision

Start with an **in-memory repository** (e.g. a `ConcurrentHashMap`-backed implementation) behind a
`AccountRepository` interface owned by the domain layer.

Constraints that still apply:
- Monetary amounts use `BigDecimal` (never `double`/`float`).
- Balance updates must be safe under concurrent deposit/withdraw (atomic per-account update).
- No persistence technology leaks into the domain model.

## Consequences

- **+** Zero infrastructure. Fast tests. Attention stays on the agentic process.
- **+** The repository interface makes a later swap (H2/JPA, PostgreSQL) a contained change.
- **−** Data is lost on restart, which is acceptable for a kata.
- **−** In-memory concurrency control differs from database transactions. A later ADR must revisit this when
  real persistence is introduced.
