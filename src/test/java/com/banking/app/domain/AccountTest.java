package com.banking.app.domain;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;

class AccountTest {

  private final AccountId id = new AccountId("A1");

  @Test
  void shouldReject_whenIdIsNull() {
    assertThatThrownBy(() -> new Account(null, Money.zero()))
        .isInstanceOf(NullPointerException.class);
    assertThatThrownBy(() -> new Account(null)).isInstanceOf(NullPointerException.class);
  }

  @Test
  void shouldReject_whenBalanceIsNull() {
    assertThatThrownBy(() -> new Account(id, null)).isInstanceOf(NullPointerException.class);
  }

  @Test
  void shouldHaveZeroBalance_whenCreatedWithIdOnly() {
    assertThat(new Account(id).balance()).isEqualTo(Money.of("0.00"));
  }

  @Test
  void shouldReturnNewAccount_whenWithBalance() {
    Account original = new Account(id, Money.of("1.00"));
    Account changed = original.withBalance(Money.of("2.00"));
    assertThat(changed.id()).isEqualTo(id);
    assertThat(changed.balance()).isEqualTo(Money.of("2.00"));
    assertThat(original.balance()).isEqualTo(Money.of("1.00"));
  }

  @Test
  void shouldReturnIncreasedCopy_whenDeposit() {
    Account original = new Account(id, Money.of("100.00"));
    assertThat(original.deposit(Money.of("50.25"))).isEqualTo(new Account(id, Money.of("150.25")));
    assertThat(original.balance()).isEqualTo(Money.of("100.00"));
  }

  @Test
  void shouldBeEqual_whenIdAndBalanceEqual() {
    assertThat(new Account(id, Money.of("1.00"))).isEqualTo(new Account(id, Money.of("1.0")));
    assertThat(new Account(id, Money.of("1.00"))).isNotEqualTo(new Account(id, Money.of("2.00")));
  }
}
