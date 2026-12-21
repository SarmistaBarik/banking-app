package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import org.junit.jupiter.api.Test;

class AccountResponseTest {

  @Test
  void shouldMapIdentifier_whenFromAccount() {
    assertThat(AccountResponse.from(new Account(new AccountId("ACC-1"))).id()).isEqualTo("ACC-1");
  }

  @Test
  void shouldExposeOnlyIdentifier_whenInspected() {
    assertThat(AccountResponse.class.getRecordComponents()).hasSize(1);
  }
}
