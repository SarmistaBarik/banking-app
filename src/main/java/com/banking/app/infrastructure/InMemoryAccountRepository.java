package com.banking.app.infrastructure;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountRepository;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import org.springframework.stereotype.Repository;

/** In-memory, thread-safe account store (ADR-0005). Starts empty. */
@Repository
public class InMemoryAccountRepository implements AccountRepository {

  private final ConcurrentMap<AccountId, Account> accounts = new ConcurrentHashMap<>();

  @Override
  public Optional<Account> findById(AccountId id) {
    return Optional.ofNullable(accounts.get(id));
  }

  @Override
  public Account save(Account account) {
    accounts.put(account.id(), account);
    return account;
  }
}
