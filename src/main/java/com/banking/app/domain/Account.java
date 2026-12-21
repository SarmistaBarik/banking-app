package com.banking.app.domain;

import java.util.Objects;

/** A bank account: an identity and a balance. */
public record Account(AccountId id, Money balance) {

  public Account {
    Objects.requireNonNull(id, "id");
    Objects.requireNonNull(balance, "balance");
  }

  /** An account with a zero balance. */
  public Account(AccountId id) {
    this(id, Money.zero());
  }

  public Account withBalance(Money newBalance) {
    return new Account(id, newBalance);
  }
}
