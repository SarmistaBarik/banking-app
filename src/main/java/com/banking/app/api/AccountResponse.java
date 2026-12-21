package com.banking.app.api;

import com.banking.app.domain.Account;

/** Response body for an account lookup: the identifier only. */
public record AccountResponse(String id) {

  static AccountResponse from(Account account) {
    return new AccountResponse(account.id().value());
  }
}
