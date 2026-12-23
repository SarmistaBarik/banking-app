package com.banking.app.domain;

import java.util.Objects;

/**
 * A request to add a positive amount to one account. Equality is the "same deposit" test (BR-22):
 * {@link Money} always has scale 2, so 10 and 10.00 are equal.
 */
public record Deposit(DepositKey key, AccountId accountId, Money amount) {

  public Deposit {
    Objects.requireNonNull(key, "key");
    Objects.requireNonNull(accountId, "accountId");
    Objects.requireNonNull(amount, "amount");
    if (amount.amount().signum() == 0) {
      throw new InvalidAmountException();
    }
  }
}
