package com.banking.app.api;

import com.banking.app.domain.Money;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

/**
 * Request body of a deposit. The amount is text so it is never read through a {@code double}
 * (ADR-0011); Jackson passes a JSON number on as its literal text.
 */
public record DepositRequest(
    @NotNull @Pattern(regexp = "^[0-9]+(\\.[0-9]{1,2})?$") String amount,
    @NotNull @Pattern(regexp = Money.CURRENCY) String currency) {}
