package com.banking.app.api;

import com.banking.app.domain.Account;

/** Response body for a balance check. The amount is a 2-decimal string (ADR-0011). */
public record BalanceResponse(String accountId, String amount, String currency) {

  static BalanceResponse from(Account account) {
    return new BalanceResponse(
        account.id().value(),
        account.balance().amount().toPlainString(),
        account.balance().currency());
  }
}
