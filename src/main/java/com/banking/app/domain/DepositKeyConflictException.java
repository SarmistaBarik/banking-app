package com.banking.app.domain;

/** Thrown when a used key comes back for a different deposit (BR-22). Never carries input. */
public class DepositKeyConflictException extends RuntimeException {

  public DepositKeyConflictException() {
    super("The deposit key was already used.");
  }
}
