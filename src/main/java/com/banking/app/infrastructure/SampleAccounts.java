package com.banking.app.infrastructure;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.Money;
import java.util.List;

/** The fixed sample accounts the service starts with (BR-11). */
final class SampleAccounts {

  private SampleAccounts() {}

  static List<Account> all() {
    return List.of(
        new Account(new AccountId("ACC-0"), Money.of("0.00")),
        new Account(new AccountId("ACC-1"), Money.of("100.00")),
        new Account(new AccountId("ACC-2"), Money.of("250.50")));
  }
}
