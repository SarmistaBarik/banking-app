# ADR-0013: Idempotency-Key header and once-only recording of deposits

- **Status:** Accepted (2026-12-23, approved by the human at G2 of FEAT-002)
- **Date:** 2026-12-23
- **Deciders:** Human (project owner), drafted by the Principal Engineer agent (FEAT-002 design)

## Context

BR-19 to BR-23 require a caller-chosen key on every deposit. A repeat must not count twice and must get the original confirmation,
one key means one deposit across all accounts, and only an accepted deposit uses up its key. Two choices are costly to change later:

1. How the key travels and how conflicting reuse is reported: every client depends on it.
2. How the balance change and the used key stay consistent. ADR-0005 only requires an atomic update *per account*, but a key spans accounts.

## Decision

**Contract.** The key travels in the request header `Idempotency-Key`, as a bare value (`Idempotency-Key: KEY-A`).
A missing or malformed key is `400`. A used key with a different account or amount is `422`. A repeat gets the same status and body as the original.

**Consistency.** A domain port `DepositRepository` has one operation, `recordOnce(key, operation)`. It is atomic **per key**: it either
returns the deposit already recorded for the key, or runs the operation and records its result; if the operation throws, nothing is recorded.
The balance change runs *inside* that operation, through `AccountRepository.update`.

**Lock order.** Always key first, then account. Code running inside `AccountRepository.update` must never call a repository.

**Retention.** Keys live in memory exactly as long as balances and are never evicted (BR-23).

## Consequences

- **+** Simultaneous copies, and one key sent for two accounts, are serialised on the key. Deposits with different keys rarely wait for each other.
- **+** A fixed lock order means no deadlock.
- **+** The header is the de facto industry name for this purpose, and it keeps retry mechanics out of the business payload.
- **−** The key store grows with every accepted deposit until restart.
- **−** Two in-memory stores are not a transaction. The only step after the balance change is storing the already computed result, so only a
  JVM-level failure such as `OutOfMemoryError` could separate them.
- **Follow-up:** the persistence ADR that replaces ADR-0005 must put both writes in one database transaction with a unique constraint on the
  key, and revisit retention.
- **Follow-up:** whether withdrawals need a key is a business decision for FEAT-003. This ADR does not decide it.

## Alternatives considered

- **Key in the JSON body:** works, but mixes delivery mechanics with the business data. Rejected.
- **`409 Conflict` for conflicting reuse:** defensible, but the IETF draft on this header uses 409 for "the original is still being processed,
  retry later" and 422 for a key reused with another payload. Retrying a conflicting reuse never helps, so 422 is the clearer signal.
- **Keys stored inside `Account`:** one atomic update, but it cannot detect a key reused on another account (BR-22). Rejected.
- **One global lock:** simplest to reason about, but serialises all deposits. Rejected, since per-key locking costs no extra code.
- **Reserve the key, change the balance, then confirm:** needs a "pending" state and clean-up after failures. Rejected.
