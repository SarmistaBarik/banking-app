package com.banking.app.api;

import com.banking.app.domain.AcceptedDeposit;

/** Confirmation of a deposit (BR-18). The balance is a 2-decimal string (ADR-0011). */
public record DepositResponse(String accountId, String balance, String currency) {

  static DepositResponse from(AcceptedDeposit accepted) {
    return new DepositResponse(
        accepted.deposit().accountId().value(),
        accepted.newBalance().amount().toPlainString(),
        accepted.newBalance().currency());
  }
}
