package com.banking.app.domain;

import java.util.function.Supplier;

/** Port for recording each deposit at most once per key (ADR-0013). */
public interface DepositRepository {

  /**
   * Runs a deposit at most once per key.
   *
   * <ol>
   *   <li>Atomic per key: for one key, {@code operation} never runs twice at the same time, and
   *       never again once a result is recorded.
   *   <li>If the key is recorded, returns that result without calling {@code operation}.
   *   <li>Otherwise runs {@code operation}, records its result and returns it.
   *   <li>If {@code operation} throws, nothing is recorded and the exception propagates.
   *   <li>{@code operation} must be short, return non-null (otherwise {@link IllegalStateException}
   *       is thrown), and never call {@code DepositRepository}. It may call {@link
   *       AccountRepository#update} (lock order: key, then account).
   * </ol>
   */
  AcceptedDeposit recordOnce(DepositKey key, Supplier<AcceptedDeposit> operation);
}
