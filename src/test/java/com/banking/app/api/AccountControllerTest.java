package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.banking.app.application.AccountQueryService;
import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountNotFoundException;
import com.banking.app.domain.Money;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

class AccountControllerTest {

  private final AccountQueryService service = mock(AccountQueryService.class);
  private final AccountController controller = new AccountController(service);

  @Test
  void shouldDelegateAndMap_whenGetAccount() {
    AccountId id = new AccountId("ACC-1");
    when(service.getAccount(id)).thenReturn(new Account(id));
    assertThat(controller.getAccount("ACC-1")).isEqualTo(new AccountResponse("ACC-1"));
  }

  @Test
  void shouldDelegateMapAndDisableCaching_whenGetBalance() {
    AccountId id = new AccountId("ACC-1");
    when(service.getAccount(id)).thenReturn(new Account(id, Money.of("100.00")));
    ResponseEntity<BalanceResponse> response = controller.getBalance("ACC-1");
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.OK);
    assertThat(response.getBody()).isEqualTo(new BalanceResponse("ACC-1", "100.00", "EUR"));
    assertThat(response.getHeaders().getFirst(HttpHeaders.CACHE_CONTROL)).contains("no-store");
  }

  @Test
  void shouldPropagateNotFound_whenGetBalanceOfUnknownAccount() {
    AccountId id = new AccountId("NOPE");
    when(service.getAccount(id)).thenThrow(new AccountNotFoundException(id));
    assertThatThrownBy(() -> controller.getBalance("NOPE"))
        .isInstanceOf(AccountNotFoundException.class);
  }
}
