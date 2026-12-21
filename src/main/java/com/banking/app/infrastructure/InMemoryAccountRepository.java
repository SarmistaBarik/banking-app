package com.banking.app.infrastructure;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountRepository;
import java.util.Collection;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import java.util.function.UnaryOperator;
import org.springframework.stereotype.Repository;

/** In-memory, thread-safe account store (ADR-0005). Starts with the sample accounts. */
@Repository
public class InMemoryAccountRepository implements AccountRepository {

  private final ConcurrentMap<AccountId, Account> accounts = new ConcurrentHashMap<>();

  public InMemoryAccountRepository() {
    this(SampleAccounts.all());
  }

  public InMemoryAccountRepository(Collection<Account> initial) {
    for (Account account : initial) {
      if (accounts.putIfAbsent(account.id(), account) != null) {
        throw new IllegalArgumentException("Duplicate account identifier");
      }
    }
  }

  @Override
  public Optional<Account> findById(AccountId id) {
    return Optional.ofNullable(accounts.get(id));
  }

  @Override
  public Account save(Account account) {
    accounts.put(account.id(), account);
    return account;
  }

  @Override
  public Optional<Account> update(AccountId id, UnaryOperator<Account> change) {
    return Optional.ofNullable(
        accounts.computeIfPresent(id, (key, current) -> checked(key, change.apply(current))));
  }

  private static Account checked(AccountId id, Account result) {
    if (result == null || !result.id().equals(id)) {
      throw new IllegalStateException("The change must return an account with the same id");
    }
    return result;
  }
}
