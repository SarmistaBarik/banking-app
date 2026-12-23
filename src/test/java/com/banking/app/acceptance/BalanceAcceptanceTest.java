package com.banking.app.acceptance;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountRepository;
import com.banking.app.domain.Money;
import java.net.URI;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@AutoConfigureMockMvc
class BalanceAcceptanceTest {

  private static final String ACC_1 =
      "{\"accountId\":\"ACC-1\",\"amount\":\"100.00\",\"currency\":\"EUR\"}";
  private static final String NOT_FOUND = "The account was not found.";
  private static final String INVALID =
      "The account identifier is invalid. It must be 1 to 64 letters, digits or hyphens.";

  @Autowired private MockMvc mvc;
  @Autowired private AccountRepository repository;

  private String body(String path) throws Exception {
    return mvc.perform(get(path)).andReturn().getResponse().getContentAsString();
  }

  @Test
  @DisplayName("FEAT-001 AC-1: balance of an existing account is returned")
  void ac1_balanceReturned() throws Exception {
    mvc.perform(get("/accounts/ACC-1/balance"))
        .andExpect(status().isOk())
        .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
        .andExpect(content().json(ACC_1, true))
        .andExpect(
            header().string("Cache-Control", org.hamcrest.Matchers.containsString("no-store")));
  }

  @Test
  @DisplayName("FEAT-001 AC-2: amount is a 2-decimal string together with currency EUR")
  void ac2_amountTwoDecimalsWithCurrency() throws Exception {
    String raw = body("/accounts/ACC-1/balance");
    assertThat(raw).contains("\"amount\":\"100.00\"").contains("\"currency\":\"EUR\"");
    mvc.perform(get("/accounts/ACC-1/balance"))
        .andExpect(jsonPath("$.amount").isString())
        .andExpect(jsonPath("$.currency").value("EUR"));
    // fractional sample value keeps its trailing digit, no scientific notation
    assertThat(body("/accounts/ACC-2/balance")).contains("\"amount\":\"250.50\"");
  }

  @Test
  @DisplayName("FEAT-001 AC-3: a zero balance is reported as 0.00 EUR")
  void ac3_zeroBalance() throws Exception {
    mvc.perform(get("/accounts/ACC-0/balance"))
        .andExpect(status().isOk())
        .andExpect(
            content()
                .json("{\"accountId\":\"ACC-0\",\"amount\":\"0.00\",\"currency\":\"EUR\"}", true));
    assertThat(body("/accounts/ACC-0/balance")).contains("\"amount\":\"0.00\"");
  }

  @Test
  @DisplayName("FEAT-001 AC-4: only the requested account is described")
  void ac4_onlyRequestedAccount() throws Exception {
    String raw = body("/accounts/ACC-1/balance");
    assertThat(raw).doesNotContain("ACC-2", "250.50", "ACC-0");
    mvc.perform(get("/accounts/ACC-1/balance"))
        .andExpect(jsonPath("$.length()").value(3))
        .andExpect(content().json(ACC_1, true));
  }

  @Test
  @DisplayName("FEAT-001 AC-5: checking a balance several times changes nothing")
  void ac5_readOnly() throws Exception {
    String first = body("/accounts/ACC-1/balance");
    for (int i = 0; i < 5; i++) {
      assertThat(body("/accounts/ACC-1/balance")).isEqualTo(first);
    }
    assertThat(repository.findById(new AccountId("ACC-1")))
        .contains(new Account(new AccountId("ACC-1"), Money.of("100.00")));
  }

  @Test
  @DisplayName("FEAT-001 AC-6: balance reflects accepted changes (via the atomic update seam)")
  void ac6_reflectsAcceptedChanges() throws Exception {
    AccountId id = new AccountId("ACC-1");
    try {
      repository.update(id, a -> a.withBalance(a.balance().plus(Money.of("50.00"))));
      repository.update(id, a -> a.withBalance(a.balance().minus(Money.of("30.00"))));
      mvc.perform(get("/accounts/ACC-1/balance"))
          .andExpect(status().isOk())
          .andExpect(
              content()
                  .json(
                      "{\"accountId\":\"ACC-1\",\"amount\":\"120.00\",\"currency\":\"EUR\"}",
                      true));
    } finally {
      repository.update(id, a -> a.withBalance(Money.of("100.00")));
    }
    assertThat(body("/accounts/ACC-1/balance")).contains("\"amount\":\"100.00\"");
  }

  @Test
  @DisplayName("FEAT-001 AC-7: unknown account is reported as not found and states no balance")
  void ac7_unknownAccount() throws Exception {
    MvcResult result =
        mvc.perform(get("/accounts/NOPE/balance"))
            .andExpect(status().isNotFound())
            .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
            .andExpect(jsonPath("$.detail").value(NOT_FOUND))
            .andReturn();
    assertThat(result.getResponse().getContentAsString())
        .doesNotContain("amount", "currency", "trace", "com.banking", "Exception");
  }

  @Test
  @DisplayName("FEAT-001 AC-8: identifier differing only in case is a different account")
  void ac8_caseSensitive() throws Exception {
    MvcResult result =
        mvc.perform(get("/accounts/acc-1/balance"))
            .andExpect(status().isNotFound())
            .andExpect(jsonPath("$.detail").value(NOT_FOUND))
            .andReturn();
    assertThat(result.getResponse().getContentAsString())
        .doesNotContain("ACC-1", "100.00", "amount");
  }

  @Test
  @DisplayName("FEAT-001 AC-9: 65-character identifier is rejected as invalid, not as not found")
  void ac9_tooLong() throws Exception {
    MvcResult result =
        mvc.perform(get("/accounts/" + "a".repeat(65) + "/balance"))
            .andExpect(status().isBadRequest())
            .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
            .andExpect(jsonPath("$.detail").value(INVALID))
            .andReturn();
    assertThat(result.getResponse().getContentAsString()).doesNotContain("amount", "currency");
  }

  @Test
  @DisplayName("FEAT-001 AC-10: identifier with disallowed characters is rejected as invalid")
  void ac10_disallowedCharacters() throws Exception {
    for (String bad : new String[] {"AC_1", "AC.1", "AC%201", "AC%C3%A91", "AC%5F1", "AC*1"}) {
      MvcResult result = mvc.perform(get(URI.create("/accounts/" + bad + "/balance"))).andReturn();
      assertThat(result.getResponse().getStatus()).as(bad).isEqualTo(400);
      assertThat(result.getResponse().getContentAsString())
          .as(bad)
          .contains(INVALID)
          .doesNotContain("amount", "currency");
    }
  }

  @Test
  @DisplayName("FEAT-001 AC-11: a 64-character identifier is valid in format and not found")
  void ac11_maxLengthValidButUnknown() throws Exception {
    String id = "b".repeat(63) + "1";
    assertThat(id).hasSize(64);
    MvcResult result =
        mvc.perform(get("/accounts/" + id + "/balance"))
            .andExpect(status().isNotFound())
            .andExpect(jsonPath("$.detail").value(NOT_FOUND))
            .andReturn();
    assertThat(result.getResponse().getContentAsString()).doesNotContain("amount", "currency");
  }

  @Test
  @DisplayName("FEAT-001 AC-13: the service starts with ACC-0, ACC-1 and ACC-2")
  void ac13_sampleAccounts() throws Exception {
    mvc.perform(get("/accounts/ACC-0/balance")).andExpect(jsonPath("$.amount").value("0.00"));
    mvc.perform(get("/accounts/ACC-1/balance")).andExpect(jsonPath("$.amount").value("100.00"));
    mvc.perform(get("/accounts/ACC-2/balance")).andExpect(jsonPath("$.amount").value("250.50"));
  }

  @Test
  @DisplayName("FEAT-001 AC-14: any client can check any account without credentials")
  void ac14_noCredentialsNeeded() throws Exception {
    mvc.perform(get("/accounts/ACC-2/balance"))
        .andExpect(status().isOk())
        .andExpect(
            content()
                .json(
                    "{\"accountId\":\"ACC-2\",\"amount\":\"250.50\",\"currency\":\"EUR\"}", true));
  }

  @Test
  @DisplayName("FEAT-001 AC-5: edge - concurrent readers during updates never see a torn balance")
  void ac5_edge_concurrentReadsSeeWholeBalances() throws Exception {
    AccountId id = new AccountId("ACC-0");
    ExecutorService pool = Executors.newFixedThreadPool(8);
    try {
      List<Callable<Void>> tasks = new ArrayList<>();
      for (int t = 0; t < 4; t++) {
        tasks.add(
            () -> {
              for (int i = 0; i < 100; i++) {
                repository.update(id, a -> a.withBalance(a.balance().plus(Money.of("0.01"))));
              }
              return null;
            });
      }
      for (int t = 0; t < 4; t++) {
        tasks.add(
            () -> {
              for (int i = 0; i < 100; i++) {
                String raw = body("/accounts/ACC-0/balance");
                assertThat(raw).matches(".*\"amount\":\"\\d+\\.\\d{2}\".*");
              }
              return null;
            });
      }
      for (Future<Void> f : pool.invokeAll(tasks)) {
        f.get();
      }
      assertThat(body("/accounts/ACC-0/balance")).contains("\"amount\":\"4.00\"");
    } finally {
      pool.shutdownNow();
      repository.update(id, a -> a.withBalance(Money.zero()));
    }
    assertThat(body("/accounts/ACC-0/balance")).contains("\"amount\":\"0.00\"");
  }

  @Test
  @DisplayName("FEAT-001 AC-1: edge - the account resource still returns only the identifier")
  void ac1_edge_accountLookupUnchanged() throws Exception {
    mvc.perform(get("/accounts/ACC-1")).andExpect(content().json("{\"id\":\"ACC-1\"}", true));
  }

  @Test
  @DisplayName("FEAT-001 AC-6: edge - balance resource accepts only reads")
  void ac6_edge_writesNotSupported() throws Exception {
    mvc.perform(post("/accounts/ACC-1/balance")).andExpect(status().isMethodNotAllowed());
    mvc.perform(delete("/accounts/ACC-1/balance"))
        .andExpect(status().isMethodNotAllowed())
        .andExpect(
            jsonPath("$.detail").value("The requested action is not supported for this resource."));
    assertThat(body("/accounts/ACC-1/balance")).contains("\"amount\":\"100.00\"");
  }

  @Test
  @DisplayName("FEAT-001 AC-7: edge - balance of an empty-looking sub-path is not a balance")
  void ac7_edge_noIdentifier() throws Exception {
    // Observed: the double slash is collapsed, so this looks up an account called "balance".
    MvcResult result =
        mvc.perform(get("/accounts//balance"))
            .andExpect(status().isNotFound())
            .andExpect(jsonPath("$.detail").value(NOT_FOUND))
            .andReturn();
    assertThat(result.getResponse().getContentAsString()).doesNotContain("amount");
  }
}
