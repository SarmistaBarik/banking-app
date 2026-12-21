package com.banking.app.domain;

import java.util.Optional;

/** Port for storing and finding accounts. */
public interface AccountRepository {

  Optional<Account> findById(AccountId id);

  Account save(Account account);
}
