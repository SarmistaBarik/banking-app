package com.banking.app.domain;

import java.util.regex.Pattern;

/** Caller-chosen key of one deposit: 1 to 64 ASCII letters, digits or hyphens, case-sensitive. */
public record DepositKey(String value) {

  public static final String FORMAT = "^[A-Za-z0-9-]{1,64}$";

  private static final Pattern PATTERN = Pattern.compile(FORMAT);

  public DepositKey {
    if (value == null || !PATTERN.matcher(value).matches()) {
      throw new InvalidDepositKeyException();
    }
  }
}
