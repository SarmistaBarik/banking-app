package com.banking.app.domain;

import java.util.Optional;
import java.util.function.UnaryOperator;

/** Port for storing and finding accounts. */
public interface AccountRepository {

  Optional<Account> findById(AccountId id);

  /**
   * Insert or replace. <b>Never</b> use it for read-modify-write of an existing account: use {@link
   * #update}.
   */
  Account save(Account account);

  /**
   * Atomically changes one account.
   *
   * <ol>
   *   <li>Atomic per account: {@code change} receives the current account and its result is stored,
   *       with no other update of that account in between.
   *   <li>Returns the stored result, or empty (without calling {@code change}) when the account
   *       does not exist.
   *   <li>If {@code change} throws, nothing is stored and the exception propagates.
   *   <li>{@code change} must return a non-null account with the same id, otherwise {@link
   *       IllegalStateException} is thrown and nothing is stored.
   *   <li>{@code change} must be fast, side-effect-free and must not call the repository.
   * </ol>
   */
  Optional<Account> update(AccountId id, UnaryOperator<Account> change);
}
