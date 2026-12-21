package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.banking.app.application.AccountQueryService;
import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import org.junit.jupiter.api.Test;

class AccountControllerTest {

  private final AccountQueryService service = mock(AccountQueryService.class);
  private final AccountController controller = new AccountController(service);

  @Test
  void shouldDelegateAndMap_whenGetAccount() {
    AccountId id = new AccountId("ACC-1");
    when(service.getAccount(id)).thenReturn(new Account(id));
    assertThat(controller.getAccount("ACC-1")).isEqualTo(new AccountResponse("ACC-1"));
  }
}
