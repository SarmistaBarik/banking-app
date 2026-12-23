package com.banking.app.acceptance;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doCallRealMethod;
import static org.mockito.Mockito.doThrow;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountRepository;
import com.banking.app.domain.Money;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.test.web.servlet.MockMvc;

@SpringBootTest
@AutoConfigureMockMvc
class DepositFailureAcceptanceTest {

  private static final String BODY = "{\"amount\":\"10.00\",\"currency\":\"EUR\"}";

  @Autowired private MockMvc mvc;
  @MockitoSpyBean private AccountRepository repository;

  @AfterEach
  void restoreSampleBalance() {
    doCallRealMethod().when(repository).update(any(), any());
    repository.update(new AccountId("ACC-1"), a -> a.withBalance(Money.of("100.00")));
  }

  private MockHttpServletResponse deposit(String key) throws Exception {
    return mvc.perform(
            post("/accounts/ACC-1/deposits")
                .header("Idempotency-Key", key)
                .contentType(MediaType.APPLICATION_JSON)
                .content(BODY))
        .andReturn()
        .getResponse();
  }

  private String balance() throws Exception {
    return mvc.perform(get("/accounts/ACC-1/balance"))
        .andReturn()
        .getResponse()
        .getContentAsString();
  }

  private static RuntimeException failure() {
    return new IllegalStateException("secret-internal-text com.banking.app.Internal");
  }

  private static void assertGenericFailure(MockHttpServletResponse response) throws Exception {
    assertThat(response.getStatus()).isEqualTo(500);
    assertThat(response.getContentType()).startsWith("application/problem+json");
    assertThat(response.getContentAsString())
        .contains("\"detail\":\"An unexpected error occurred.\"")
        .doesNotContain(
            "secret-internal-text", "IllegalStateException", "com.banking", "trace", "balance");
  }

  @Test
  @DisplayName("FEAT-002 AC-20: an unexpected failure does not leak internals")
  void ac20_failureDoesNotLeak() throws Exception {
    doThrow(failure()).when(repository).update(any(), any());

    assertGenericFailure(deposit("KEY-" + UUID.randomUUID()));

    assertThat(balance()).contains("\"amount\":\"100.00\"");
  }

  @Test
  @DisplayName("FEAT-002 AC-33: a failed deposit does not use up its key")
  void ac33_failedKeyStaysFree() throws Exception {
    String key = "KEY-A-" + UUID.randomUUID();
    doThrow(failure()).when(repository).update(any(), any());
    assertGenericFailure(deposit(key));

    doCallRealMethod().when(repository).update(any(), any());
    MockHttpServletResponse retry = deposit(key);

    assertThat(retry.getStatus()).isEqualTo(200);
    assertThat(retry.getContentAsString()).contains("\"balance\":\"110.00\"");
    assertThat(balance()).contains("\"amount\":\"110.00\"");
  }

  @Test
  @DisplayName("FEAT-002 AC-33: edge - a copy sent alongside a failing one still counts once")
  void ac33_edge_simultaneousCopyOfFailingDeposit() throws Exception {
    String key = "KEY-A-" + UUID.randomUUID();
    doThrow(failure()).doCallRealMethod().when(repository).update(any(), any());

    CompletableFuture<Integer> first = CompletableFuture.supplyAsync(() -> status(key));
    CompletableFuture<Integer> second = CompletableFuture.supplyAsync(() -> status(key));

    assertThat(new Integer[] {first.get(10, TimeUnit.SECONDS), second.get(10, TimeUnit.SECONDS)})
        .containsExactlyInAnyOrder(500, 200);
    assertThat(balance()).contains("\"amount\":\"110.00\"");
  }

  private int status(String key) {
    try {
      return deposit(key).getStatus();
    } catch (Exception e) {
      throw new IllegalStateException(e);
    }
  }
}
