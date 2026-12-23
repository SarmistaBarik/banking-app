package com.banking.app.domain;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class MoneyTest {

  @Test
  void shouldNormaliseToTwoDecimals_whenParsed() {
    assertThat(Money.of("100.00").amount().toPlainString()).isEqualTo("100.00");
    assertThat(Money.of("100").amount().toPlainString()).isEqualTo("100.00");
    assertThat(Money.of("100.5").amount().toPlainString()).isEqualTo("100.50");
    assertThat(Money.of("100.5").amount().scale()).isEqualTo(2);
  }

  @Test
  void shouldBeZeroWithTwoDecimals_whenZero() {
    assertThat(Money.zero().amount().toPlainString()).isEqualTo("0.00");
  }

  @Test
  void shouldRejectWithoutRounding_whenMoreThanTwoDecimals() {
    assertThatThrownBy(() -> Money.of("1.005")).isInstanceOf(InvalidAmountException.class);
  }

  @Test
  void shouldReject_whenNegative() {
    assertThatThrownBy(() -> Money.of("-0.01")).isInstanceOf(InvalidAmountException.class);
  }

  @Test
  void shouldReject_whenNullOrUnparsable() {
    assertThatThrownBy(() -> Money.of(null)).isInstanceOf(InvalidAmountException.class);
    assertThatThrownBy(() -> Money.of("abc")).isInstanceOf(InvalidAmountException.class);
    assertThatThrownBy(() -> new Money(null)).isInstanceOf(InvalidAmountException.class);
  }

  @Test
  void shouldReject_whenScaleIsNegative() {
    for (String value : new String[] {"1E+3", "1E+999999999", "1E+2147483647"}) {
      assertThatThrownBy(() -> Money.of(value)).isInstanceOf(InvalidAmountException.class);
    }
  }

  @Test
  void shouldNotLeakInput_whenRejected() {
    assertThatThrownBy(() -> Money.of("secret-abc"))
        .hasMessage("Amount must be zero or positive with at most 2 decimal places.")
        .hasMessageNotContaining("secret");
  }

  @Test
  void shouldBeEqual_whenNumericallyEqual() {
    assertThat(Money.of("2.0")).isEqualTo(Money.of("2.00"));
    assertThat(Money.of("2.0")).hasSameHashCodeAs(Money.of("2.00"));
  }

  @Test
  void shouldAddAndSubtractExactly() {
    assertThat(Money.of("0.10").plus(Money.of("0.20"))).isEqualTo(Money.of("0.30"));
    assertThat(Money.of("100.00").plus(Money.of("50.00")).minus(Money.of("30.00")))
        .isEqualTo(Money.of("120.00"));
  }

  @Test
  void shouldReject_whenSubtractionGoesNegative() {
    assertThatThrownBy(() -> Money.of("1.00").minus(Money.of("1.01")))
        .isInstanceOf(InvalidAmountException.class);
  }

  @Test
  void shouldReportEuro() {
    assertThat(Money.zero().currency()).isEqualTo("EUR");
  }

  @Test
  void shouldAcceptVeryLargeValue() {
    String big = "123456789012345678901234567890.12";
    assertThat(Money.of(big).amount()).isEqualTo(new BigDecimal(big));
  }
}
