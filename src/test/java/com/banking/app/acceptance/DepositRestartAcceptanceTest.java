package com.banking.app.acceptance;

import static org.assertj.core.api.Assertions.assertThat;

import com.banking.app.BankingApplication;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.skyscreamer.jsonassert.JSONAssert;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.context.ConfigurableApplicationContext;

/** Real HTTP against an application that is started, stopped and started again. */
class DepositRestartAcceptanceTest {

  private static final String CONFIRMATION =
      "{\"accountId\":\"ACC-1\",\"balance\":\"110.00\",\"currency\":\"EUR\"}";

  private final HttpClient client = HttpClient.newHttpClient();

  private static ConfigurableApplicationContext start() {
    return new SpringApplicationBuilder(BankingApplication.class).run("--server.port=0");
  }

  private HttpResponse<String> deposit(ConfigurableApplicationContext context) throws Exception {
    String port = context.getEnvironment().getProperty("local.server.port");
    HttpRequest request =
        HttpRequest.newBuilder(URI.create("http://localhost:" + port + "/accounts/ACC-1/deposits"))
            .timeout(Duration.ofSeconds(10))
            .header("Content-Type", "application/json")
            .header("Idempotency-Key", "KEY-A")
            .POST(
                HttpRequest.BodyPublishers.ofString("{\"amount\":\"10.00\",\"currency\":\"EUR\"}"))
            .build();
    return client.send(request, HttpResponse.BodyHandlers.ofString());
  }

  @Test
  @DisplayName("FEAT-002 AC-34: a restart forgets used keys together with balances")
  void ac34_restartForgetsKeys() throws Exception {
    ConfigurableApplicationContext before = start();
    try {
      HttpResponse<String> first = deposit(before);
      assertThat(first.statusCode()).isEqualTo(200);
      JSONAssert.assertEquals(CONFIRMATION, first.body(), true);
    } finally {
      before.close();
    }

    ConfigurableApplicationContext after = start();
    try {
      HttpResponse<String> again = deposit(after);
      assertThat(again.statusCode()).isEqualTo(200);
      JSONAssert.assertEquals(CONFIRMATION, again.body(), true);

      // A further copy is now a repeat of the new deposit: it was counted exactly once.
      JSONAssert.assertEquals(CONFIRMATION, deposit(after).body(), true);
    } finally {
      after.close();
    }
  }
}
