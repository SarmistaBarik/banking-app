package com.banking.app.domain;

/** Thrown when an account identifier breaks the format rule. Never carries the rejected value. */
public class InvalidAccountIdException extends RuntimeException {

  public InvalidAccountIdException() {
    super("Account identifier must be 1 to 64 letters, digits or hyphens.");
  }
}
