package com.banking.app.domain;

import java.math.BigDecimal;
import java.math.RoundingMode;

/** A non-negative EUR amount with exactly 2 decimals. Never rounds (ADR-0011). */
public record Money(BigDecimal amount) {

  public static final String CURRENCY = "EUR";

  public Money {
    // A negative scale (1E+999999999) is refused before setScale would expand it to a huge number.
    if (amount == null || amount.signum() < 0 || amount.scale() < 0 || amount.scale() > 2) {
      throw new InvalidAmountException();
    }
    amount = amount.setScale(2, RoundingMode.UNNECESSARY);
  }

  public static Money of(String value) {
    if (value == null) {
      throw new InvalidAmountException();
    }
    try {
      return new Money(new BigDecimal(value));
    } catch (NumberFormatException e) {
      throw new InvalidAmountException();
    }
  }

  public static Money zero() {
    return new Money(BigDecimal.ZERO);
  }

  public Money plus(Money other) {
    return new Money(amount.add(other.amount));
  }

  public Money minus(Money other) {
    return new Money(amount.subtract(other.amount));
  }

  public String currency() {
    return CURRENCY;
  }
}
