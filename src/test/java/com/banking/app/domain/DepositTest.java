package com.banking.app.domain;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;

class DepositTest {

  private final DepositKey key = new DepositKey("KEY-A");
  private final AccountId id = new AccountId("ACC-1");

  @Test
  void shouldBeTheSameDeposit_whenAmountIsWrittenDifferently() {
    assertThat(new Deposit(key, id, Money.of("10")))
        .isEqualTo(new Deposit(key, id, Money.of("10.00")));
  }

  @Test
  void shouldDiffer_whenAmountOrAccountDiffers() {
    Deposit deposit = new Deposit(key, id, Money.of("10"));
    assertThat(deposit).isNotEqualTo(new Deposit(key, id, Money.of("20")));
    assertThat(deposit).isNotEqualTo(new Deposit(key, new AccountId("ACC-2"), Money.of("10")));
  }

  @Test
  void shouldReject_whenZeroAmount() {
    assertThatThrownBy(() -> new Deposit(key, id, Money.zero()))
        .isInstanceOf(InvalidAmountException.class);
  }

  @Test
  void shouldReject_whenAnyComponentIsNull() {
    assertThatThrownBy(() -> new Deposit(null, id, Money.of("1")))
        .isInstanceOf(NullPointerException.class);
    assertThatThrownBy(() -> new Deposit(key, null, Money.of("1")))
        .isInstanceOf(NullPointerException.class);
    assertThatThrownBy(() -> new Deposit(key, id, null)).isInstanceOf(NullPointerException.class);
    assertThatThrownBy(() -> new AcceptedDeposit(null, Money.zero()))
        .isInstanceOf(NullPointerException.class);
    assertThatThrownBy(() -> new AcceptedDeposit(new Deposit(key, id, Money.of("1")), null))
        .isInstanceOf(NullPointerException.class);
  }
}
