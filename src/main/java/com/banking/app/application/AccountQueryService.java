package com.banking.app.application;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountNotFoundException;
import com.banking.app.domain.AccountRepository;
import org.springframework.stereotype.Service;

/** Read-only account lookups. */
@Service
public class AccountQueryService {

  private final AccountRepository repository;

  public AccountQueryService(AccountRepository repository) {
    this.repository = repository;
  }

  public Account getAccount(AccountId id) {
    return repository.findById(id).orElseThrow(() -> new AccountNotFoundException(id));
  }
}
