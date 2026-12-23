package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;

import com.banking.app.domain.AcceptedDeposit;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.Deposit;
import com.banking.app.domain.DepositKey;
import com.banking.app.domain.Money;
import org.junit.jupiter.api.Test;

class DepositResponseTest {

  @Test
  void shouldMapAccountNewBalanceAndCurrency() {
    Deposit deposit =
        new Deposit(new DepositKey("KEY-A"), new AccountId("ACC-1"), Money.of("50.25"));
    assertThat(DepositResponse.from(new AcceptedDeposit(deposit, Money.of("150.2"))))
        .isEqualTo(new DepositResponse("ACC-1", "150.20", "EUR"));
  }
}
