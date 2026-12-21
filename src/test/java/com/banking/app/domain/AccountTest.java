package com.banking.app.domain;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;

class AccountTest {

  @Test
  void shouldReject_whenIdIsNull() {
    assertThatThrownBy(() -> new Account(null)).isInstanceOf(NullPointerException.class);
  }

  @Test
  void shouldBeEqual_whenIdsEqual() {
    assertThat(new Account(new AccountId("A1"))).isEqualTo(new Account(new AccountId("A1")));
  }
}
