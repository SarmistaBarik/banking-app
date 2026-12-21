package com.banking.app.domain;

/** Thrown when no account exists for a valid identifier. */
public class AccountNotFoundException extends RuntimeException {

  private final transient AccountId id;

  public AccountNotFoundException(AccountId id) {
    super("Account not found.");
    this.id = id;
  }

  /** The requested identifier, for server-side use only. */
  public AccountId id() {
    return id;
  }
}
