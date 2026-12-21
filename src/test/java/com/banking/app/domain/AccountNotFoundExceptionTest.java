package com.banking.app.domain;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class AccountNotFoundExceptionTest {

  @Test
  void shouldKeepIdAndUseFixedMessage_whenCreated() {
    AccountId id = new AccountId("ACC-1");
    AccountNotFoundException ex = new AccountNotFoundException(id);
    assertThat(ex.id()).isEqualTo(id);
    assertThat(ex).hasMessage("Account not found.");
  }
}
