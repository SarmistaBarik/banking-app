package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.Money;
import org.junit.jupiter.api.Test;

class BalanceResponseTest {

  @Test
  void shouldMapIdAmountAndCurrency_whenFromAccount() {
    BalanceResponse response =
        BalanceResponse.from(new Account(new AccountId("ACC-1"), Money.of("100")));
    assertThat(response).isEqualTo(new BalanceResponse("ACC-1", "100.00", "EUR"));
  }

  @Test
  void shouldShowTwoZeroDecimals_whenBalanceIsZero() {
    assertThat(BalanceResponse.from(new Account(new AccountId("ACC-0"))).amount())
        .isEqualTo("0.00");
  }

  @Test
  void shouldExposeExactlyThreeComponents_whenInspected() {
    assertThat(BalanceResponse.class.getRecordComponents()).hasSize(3);
  }
}
