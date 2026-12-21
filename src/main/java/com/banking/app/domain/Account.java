package com.banking.app.domain;

import java.util.Objects;

/** A bank account. For now it only has an identity. */
public record Account(AccountId id) {

  public Account {
    Objects.requireNonNull(id, "id");
  }
}
