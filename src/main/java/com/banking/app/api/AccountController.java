package com.banking.app.api;

import com.banking.app.application.AccountQueryService;
import com.banking.app.domain.AccountId;
import jakarta.validation.constraints.Pattern;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Read-only account resource. Deliberately not @Validated: see design section 4. */
@RestController
@RequestMapping("/accounts")
public class AccountController {

  private final AccountQueryService service;

  public AccountController(AccountQueryService service) {
    this.service = service;
  }

  @GetMapping("/{id}")
  public AccountResponse getAccount(@PathVariable @Pattern(regexp = AccountId.FORMAT) String id) {
    return AccountResponse.from(service.getAccount(new AccountId(id)));
  }
}
