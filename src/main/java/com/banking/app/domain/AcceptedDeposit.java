package com.banking.app.domain;

import java.util.Objects;

/** A deposit that was applied, with the balance right after it. A repeat receives this again. */
public record AcceptedDeposit(Deposit deposit, Money newBalance) {

  public AcceptedDeposit {
    Objects.requireNonNull(deposit, "deposit");
    Objects.requireNonNull(newBalance, "newBalance");
  }
}
