package com.banking.app.domain;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;

class DepositKeyTest {

  @Test
  void shouldAccept_whenOneToSixtyFourLettersDigitsOrHyphens() {
    assertThat(new DepositKey("a").value()).isEqualTo("a");
    assertThat(new DepositKey("Ab-9".repeat(16)).value()).hasSize(64);
  }

  @Test
  void shouldBeCaseSensitive() {
    assertThat(new DepositKey("KEY-A")).isNotEqualTo(new DepositKey("key-a"));
  }

  @Test
  void shouldReject_whenNullOrBadFormat() {
    for (String value : new String[] {null, "", "a".repeat(65), "K_1", " K", "K,K", "K\n"}) {
      assertThatThrownBy(() -> new DepositKey(value))
          .isInstanceOf(InvalidDepositKeyException.class)
          .hasMessage("The deposit key is invalid.");
    }
  }
}
