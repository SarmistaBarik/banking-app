package com.banking.app.api;

import com.banking.app.application.DepositService;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.Deposit;
import com.banking.app.domain.DepositKey;
import com.banking.app.domain.Money;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Deposits into an account. Deliberately not @Validated, like {@link AccountController}. */
@RestController
@RequestMapping("/accounts")
public class DepositController {

  private final DepositService service;

  public DepositController(DepositService service) {
    this.service = service;
  }

  @PostMapping("/{id}/deposits")
  public ResponseEntity<DepositResponse> deposit(
      @PathVariable @Pattern(regexp = AccountId.FORMAT) String id,
      // Not required by Spring, so that a missing key gets the same answer as a malformed one.
      @RequestHeader(name = "Idempotency-Key", required = false)
          @NotNull
          @Pattern(regexp = DepositKey.FORMAT)
          String idempotencyKey,
      @Valid @RequestBody DepositRequest request) {
    Deposit deposit =
        new Deposit(new DepositKey(idempotencyKey), new AccountId(id), Money.of(request.amount()));
    return ResponseEntity.ok()
        .cacheControl(CacheControl.noStore())
        .body(DepositResponse.from(service.deposit(deposit)));
  }
}
