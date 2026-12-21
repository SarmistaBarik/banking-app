package com.banking.app.domain;

/**
 * Thrown when an amount is negative, malformed or has too many decimals. Never carries the value.
 */
public class InvalidAmountException extends RuntimeException {

  public InvalidAmountException() {
    super("Amount must be zero or positive with at most 2 decimal places.");
  }
}
