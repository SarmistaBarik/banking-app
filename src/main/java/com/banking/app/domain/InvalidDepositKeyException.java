package com.banking.app.domain;

/** Thrown when a deposit key is missing or malformed. Never carries the value. */
public class InvalidDepositKeyException extends RuntimeException {

  public InvalidDepositKeyException() {
    super("The deposit key is invalid.");
  }
}
