package com.banking.app.domain;

import java.util.regex.Pattern;

/** Identifier of an account: 1 to 64 ASCII letters, digits or hyphens, compared exactly. */
public record AccountId(String value) {

  public static final String FORMAT = "^[A-Za-z0-9-]{1,64}$";

  private static final Pattern PATTERN = Pattern.compile(FORMAT);

  public AccountId {
    if (value == null || !PATTERN.matcher(value).matches()) {
      throw new InvalidAccountIdException();
    }
  }

  @Override
  public String toString() {
    return value;
  }
}
