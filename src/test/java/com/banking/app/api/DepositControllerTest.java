package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.banking.app.application.DepositService;
import com.banking.app.domain.AcceptedDeposit;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.Deposit;
import com.banking.app.domain.DepositKey;
import com.banking.app.domain.Money;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

class DepositControllerTest {

  private final DepositService service = mock(DepositService.class);
  private final DepositController controller = new DepositController(service);

  @Test
  void shouldDelegateMapAndDisableCaching() {
    Deposit deposit =
        new Deposit(new DepositKey("KEY-A"), new AccountId("ACC-1"), Money.of("50.25"));
    when(service.deposit(deposit)).thenReturn(new AcceptedDeposit(deposit, Money.of("150.25")));

    ResponseEntity<DepositResponse> response =
        controller.deposit("ACC-1", "KEY-A", new DepositRequest("50.25", "EUR"));

    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.OK);
    assertThat(response.getBody()).isEqualTo(new DepositResponse("ACC-1", "150.25", "EUR"));
    assertThat(response.getHeaders().getFirst(HttpHeaders.CACHE_CONTROL)).contains("no-store");
  }
}
