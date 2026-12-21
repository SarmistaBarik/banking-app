package com.banking.app.domain;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.NullSource;
import org.junit.jupiter.params.provider.ValueSource;

class AccountIdTest {

  @ParameterizedTest
  @ValueSource(strings = {"7", "ACC-1", "acc-1", "-"})
  void shouldAccept_whenIdentifierIsValid(String value) {
    assertThat(new AccountId(value).value()).isEqualTo(value);
  }

  @Test
  void shouldAccept_when64Characters() {
    String value = "a".repeat(64);
    assertThat(new AccountId(value).value()).isEqualTo(value);
  }

  @ParameterizedTest
  @NullSource
  @ValueSource(strings = {"", "AC_1", "AC 1", "AC.1", "é1", "ACC-1\n", " ACC-1"})
  void shouldReject_whenIdentifierIsInvalid(String value) {
    assertThatThrownBy(() -> new AccountId(value))
        .isInstanceOf(InvalidAccountIdException.class)
        .hasMessage("Account identifier must be 1 to 64 letters, digits or hyphens.");
  }

  @Test
  void shouldReject_when65Characters() {
    String value = "a".repeat(65);
    assertThatThrownBy(() -> new AccountId(value))
        .isInstanceOf(InvalidAccountIdException.class)
        .hasMessageNotContaining(value);
  }

  @Test
  void shouldBeCaseSensitive_whenComparing() {
    assertThat(new AccountId("ACC-1")).isNotEqualTo(new AccountId("acc-1"));
  }

  @Test
  void shouldBeEqual_whenValuesEqual() {
    assertThat(new AccountId("ACC-1"))
        .isEqualTo(new AccountId("ACC-1"))
        .hasSameHashCodeAs(new AccountId("ACC-1"));
  }

  @Test
  void shouldPrintValue_whenToString() {
    assertThat(new AccountId("ACC-1")).hasToString("ACC-1");
  }
}
