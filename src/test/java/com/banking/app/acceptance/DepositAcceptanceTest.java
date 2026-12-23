package com.banking.app.acceptance;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountRepository;
import com.banking.app.domain.Money;
import java.net.URI;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.RepeatedTest;
import org.junit.jupiter.api.Test;
import org.skyscreamer.jsonassert.JSONAssert;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@AutoConfigureMockMvc
class DepositAcceptanceTest {

  private static final String NOT_FOUND = "The account was not found.";
  private static final String INVALID_ID =
      "The account identifier is invalid. It must be 1 to 64 letters, digits or hyphens.";
  private static final String INVALID_AMOUNT =
      "The amount is invalid. It must be a plain number greater than zero with at most 2 decimal"
          + " places.";
  private static final String INVALID_CURRENCY = "The currency is invalid. It must be EUR.";
  private static final String INVALID_KEY =
      "The Idempotency-Key header is invalid. It must be 1 to 64 letters, digits or hyphens.";
  private static final String CONFLICT =
      "The idempotency key was already used for a different deposit.";
  private static final String GENERIC = "The request could not be processed.";

  @Autowired private MockMvc mvc;
  @Autowired private AccountRepository repository;

  @AfterEach
  void restoreSampleBalances() {
    restore("ACC-0", "0.00");
    restore("ACC-1", "100.00");
    restore("ACC-2", "250.50");
  }

  private void restore(String id, String balance) {
    repository.update(new AccountId(id), a -> a.withBalance(Money.of(balance)));
  }

  /** Used keys cannot be cleared, so every test takes fresh ones. */
  private static String newKey() {
    return "KEY-A-" + UUID.randomUUID();
  }

  private static String json(String amount) {
    return "{\"amount\":\"" + amount + "\",\"currency\":\"EUR\"}";
  }

  private MockHttpServletResponse send(String id, String key, String body) throws Exception {
    MockHttpServletRequestBuilder request =
        post(URI.create("/accounts/" + id + "/deposits"))
            .contentType(MediaType.APPLICATION_JSON)
            .content(body);
    if (key != null) {
      request.header("Idempotency-Key", key);
    }
    return mvc.perform(request).andReturn().getResponse();
  }

  private MockHttpServletResponse deposit(String id, String key, String amount) throws Exception {
    return send(id, key, json(amount));
  }

  private static void assertAccepted(MockHttpServletResponse response, String id, String balance)
      throws Exception {
    assertThat(response.getStatus()).as(response.getContentAsString()).isEqualTo(200);
    assertThat(response.getContentType()).startsWith("application/json");
    JSONAssert.assertEquals(
        "{\"accountId\":\"" + id + "\",\"balance\":\"" + balance + "\",\"currency\":\"EUR\"}",
        response.getContentAsString(),
        true);
  }

  private static void assertRejected(MockHttpServletResponse response, int status, String detail)
      throws Exception {
    String body = response.getContentAsString();
    assertThat(response.getStatus()).as(body).isEqualTo(status);
    assertThat(response.getContentType()).startsWith("application/problem+json");
    assertThat(body)
        .contains("\"detail\":\"" + detail + "\"")
        .doesNotContain("com.banking", "Exception", "jackson", "trace", "balance");
  }

  private void assertBalance(String id, String amount) throws Exception {
    String body =
        mvc.perform(get("/accounts/" + id + "/balance"))
            .andReturn()
            .getResponse()
            .getContentAsString();
    JSONAssert.assertEquals(
        "{\"accountId\":\"" + id + "\",\"amount\":\"" + amount + "\",\"currency\":\"EUR\"}",
        body,
        true);
  }

  private void assertSampleBalancesUntouched() throws Exception {
    assertBalance("ACC-0", "0.00");
    assertBalance("ACC-1", "100.00");
    assertBalance("ACC-2", "250.50");
  }

  /** Releases all calls at the same moment and returns their answers in the given order. */
  private static List<MockHttpServletResponse> atTheSameMoment(
      List<Callable<MockHttpServletResponse>> calls) throws Exception {
    ExecutorService pool = Executors.newFixedThreadPool(calls.size());
    try {
      CyclicBarrier barrier = new CyclicBarrier(calls.size());
      List<Future<MockHttpServletResponse>> futures = new ArrayList<>();
      for (Callable<MockHttpServletResponse> call : calls) {
        futures.add(
            pool.submit(
                () -> {
                  barrier.await(10, TimeUnit.SECONDS);
                  return call.call();
                }));
      }
      List<MockHttpServletResponse> responses = new ArrayList<>();
      for (Future<MockHttpServletResponse> future : futures) {
        responses.add(future.get(30, TimeUnit.SECONDS));
      }
      return responses;
    } finally {
      pool.shutdownNow();
    }
  }

  @Test
  @DisplayName("FEAT-002 AC-1: an accepted deposit increases the balance and is confirmed")
  void ac1_acceptedAndConfirmed() throws Exception {
    MockHttpServletResponse response = deposit("ACC-1", newKey(), "50.25");

    assertAccepted(response, "ACC-1", "150.25");
    assertThat(response.getHeader("Cache-Control")).contains("no-store");
    assertBalance("ACC-1", "150.25");
  }

  @Test
  @DisplayName("FEAT-002 AC-2: a deposit into an empty account")
  void ac2_emptyAccount() throws Exception {
    assertAccepted(deposit("ACC-0", newKey(), "20.00"), "ACC-0", "20.00");
    assertBalance("ACC-0", "20.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-3: the smallest amount 0.01 is accepted")
  void ac3_smallestAmount() throws Exception {
    assertAccepted(deposit("ACC-1", newKey(), "0.01"), "ACC-1", "100.01");
    assertBalance("ACC-1", "100.01");
  }

  @Test
  @DisplayName("FEAT-002 AC-4: a very large deposit is accepted and exact")
  void ac4_veryLargeDeposit() throws Exception {
    assertAccepted(deposit("ACC-1", newKey(), "1000000000.00"), "ACC-1", "1000000100.00");
    assertBalance("ACC-1", "1000000100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-4: edge - a 1,000-digit amount is accepted and exact")
  void ac4_edge_thousandDigits() throws Exception {
    String amount = "1" + "0".repeat(996) + "000";
    String expected = "1" + "0".repeat(996) + "100.00";

    assertAccepted(deposit("ACC-1", newKey(), amount), "ACC-1", expected);
    assertBalance("ACC-1", expected);
  }

  @Test
  @DisplayName("FEAT-002 AC-5: a deposit affects only the requested account")
  void ac5_onlyRequestedAccount() throws Exception {
    assertAccepted(deposit("ACC-1", newKey(), "10.00"), "ACC-1", "110.00");

    assertBalance("ACC-2", "250.50");
    assertBalance("ACC-0", "0.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-6: equal deposits with different keys both count")
  void ac6_differentKeysBothCount() throws Exception {
    assertAccepted(deposit("ACC-1", newKey(), "10.00"), "ACC-1", "110.00");
    assertAccepted(deposit("ACC-1", newKey(), "10.00"), "ACC-1", "120.00");
    assertBalance("ACC-1", "120.00");
  }

  @RepeatedTest(20)
  @DisplayName("FEAT-002 AC-7: two simultaneous deposits both count")
  void ac7_simultaneousDeposits() throws Exception {
    List<MockHttpServletResponse> responses =
        atTheSameMoment(
            List.of(
                () -> deposit("ACC-1", newKey(), "10.00"),
                () -> deposit("ACC-1", newKey(), "25.00")));

    assertThat(responses).allSatisfy(r -> assertThat(r.getStatus()).isEqualTo(200));
    assertBalance("ACC-1", "135.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-7: edge - 32 simultaneous deposits of 0.01 lose nothing")
  void ac7_edge_manySimultaneousDeposits() throws Exception {
    List<Callable<MockHttpServletResponse>> calls = new ArrayList<>();
    for (int i = 0; i < 32; i++) {
      calls.add(() -> deposit("ACC-1", newKey(), "0.01"));
    }

    assertThat(atTheSameMoment(calls)).allSatisfy(r -> assertThat(r.getStatus()).isEqualTo(200));
    assertBalance("ACC-1", "100.32");
  }

  @Test
  @DisplayName("FEAT-002 AC-8: any client can deposit without credentials")
  void ac8_noCredentials() throws Exception {
    assertAccepted(deposit("ACC-2", newKey(), "5.00"), "ACC-2", "255.50");
    assertBalance("ACC-2", "255.50");
  }

  @Test
  @DisplayName("FEAT-002 AC-9: a zero amount is rejected")
  void ac9_zeroRejected() throws Exception {
    for (String zero : new String[] {"0.00", "0", "0.0", "000"}) {
      assertRejected(deposit("ACC-1", newKey(), zero), 400, INVALID_AMOUNT);
    }
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-10: a negative amount is rejected")
  void ac10_negativeRejected() throws Exception {
    assertRejected(deposit("ACC-1", newKey(), "-10.00"), 400, INVALID_AMOUNT);
    assertRejected(
        send("ACC-1", newKey(), "{\"amount\":-10.00,\"currency\":\"EUR\"}"), 400, INVALID_AMOUNT);
    assertRejected(deposit("ACC-1", newKey(), "-0"), 400, INVALID_AMOUNT);
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-11: a non-numeric amount is rejected")
  void ac11_nonNumericRejected() throws Exception {
    String[] bad = {
      "ten",
      "",
      " ",
      " 10",
      "10 ",
      "+10",
      "1E+3",
      "1e3",
      "1E+999999999",
      "10,50",
      "1,000.00",
      "10.",
      ".5",
      "NaN",
      "Infinity",
      "0x10",
      "\\u0661\\u0660"
    };
    for (String amount : bad) {
      assertRejected(deposit("ACC-1", newKey(), amount), 400, INVALID_AMOUNT);
    }
    for (String literal : new String[] {"1e3", "1E+999999999", "true"}) {
      assertRejected(
          send("ACC-1", newKey(), "{\"amount\":" + literal + ",\"currency\":\"EUR\"}"),
          400,
          INVALID_AMOUNT);
    }
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-12: a missing amount is rejected")
  void ac12_missingAmountRejected() throws Exception {
    assertRejected(send("ACC-1", newKey(), "{\"currency\":\"EUR\"}"), 400, INVALID_AMOUNT);
    assertRejected(
        send("ACC-1", newKey(), "{\"amount\":null,\"currency\":\"EUR\"}"), 400, INVALID_AMOUNT);
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-13: more than 2 decimal places is rejected, not rounded")
  void ac13_threeDecimalsRejected() throws Exception {
    for (String amount : new String[] {"10.005", "10.500", "0.001", "99.999"}) {
      assertRejected(deposit("ACC-1", newKey(), amount), 400, INVALID_AMOUNT);
    }
    assertRejected(
        send("ACC-1", newKey(), "{\"amount\":10.005,\"currency\":\"EUR\"}"), 400, INVALID_AMOUNT);
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-14: a currency other than EUR is rejected")
  void ac14_otherCurrencyRejected() throws Exception {
    for (String currency : new String[] {"USD", "eur", "Eur", "", " EUR", "EURO"}) {
      assertRejected(
          send("ACC-1", newKey(), "{\"amount\":\"10.00\",\"currency\":\"" + currency + "\"}"),
          400,
          INVALID_CURRENCY);
    }
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-15: a missing currency is rejected")
  void ac15_missingCurrencyRejected() throws Exception {
    assertRejected(send("ACC-1", newKey(), "{\"amount\":\"10.00\"}"), 400, INVALID_CURRENCY);
    assertRejected(
        send("ACC-1", newKey(), "{\"amount\":\"10.00\",\"currency\":null}"), 400, INVALID_CURRENCY);
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-16: a deposit to an unknown account is reported as not found")
  void ac16_unknownAccount() throws Exception {
    assertRejected(deposit("NOPE", newKey(), "10.00"), 404, NOT_FOUND);

    assertThat(repository.findById(new AccountId("NOPE"))).isEmpty();
    assertSampleBalancesUntouched();
  }

  @Test
  @DisplayName("FEAT-002 AC-17: an identifier differing only in case is a different account")
  void ac17_caseSensitiveAccount() throws Exception {
    assertRejected(deposit("acc-1", newKey(), "10.00"), 404, NOT_FOUND);

    assertThat(repository.findById(new AccountId("acc-1"))).isEmpty();
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-18: an identifier in an invalid format is rejected")
  void ac18_invalidIdentifier() throws Exception {
    for (String id : new String[] {"AC_1", "AC.1", "AC%201", "a".repeat(65)}) {
      assertRejected(deposit(id, newKey(), "10.00"), 400, INVALID_ID);
    }
    assertSampleBalancesUntouched();
  }

  @Test
  @DisplayName("FEAT-002 AC-19: a request that cannot be understood is rejected generically")
  void ac19_garbledRejectedGenerically() throws Exception {
    String[] bodies = {
      "{\"amount\":\"10.00\",\"curr",
      "%%%garbled",
      "",
      "null",
      "[]",
      "\"10.00\"",
      "{\"amount\":{},\"currency\":\"EUR\"}",
      "{\"amount\":[\"1\",\"2\"],\"currency\":\"EUR\"}",
      "{\"amount\":\"10.00\",\"currency\":\"EUR\",\"note\":\"" + "x".repeat(20_000) + "\"}"
    };
    for (String body : bodies) {
      assertRejected(send("ACC-1", newKey(), body), 400, GENERIC);
    }
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-19: edge - wrong content type and wrong method change nothing")
  void ac19_edge_contentTypeAndMethod() throws Exception {
    MockHttpServletResponse text =
        mvc.perform(
                post("/accounts/ACC-1/deposits")
                    .header("Idempotency-Key", newKey())
                    .contentType(MediaType.TEXT_PLAIN)
                    .content(json("10.00")))
            .andReturn()
            .getResponse();
    assertRejected(text, 415, GENERIC);

    for (MockHttpServletRequestBuilder request :
        List.of(get("/accounts/ACC-1/deposits"), delete("/accounts/ACC-1/deposits"))) {
      assertThat(mvc.perform(request).andReturn().getResponse().getStatus()).isEqualTo(405);
    }
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-21: amounts with fewer than 2 decimal places are accepted")
  void ac21_fewerDecimals() throws Exception {
    assertAccepted(deposit("ACC-1", newKey(), "10"), "ACC-1", "110.00");
    assertAccepted(deposit("ACC-1", newKey(), "10.5"), "ACC-1", "120.50");
    assertBalance("ACC-1", "120.50");
  }

  @Test
  @DisplayName("FEAT-002 AC-21: edge - the same amounts sent as JSON numbers are accepted")
  void ac21_edge_jsonNumbers() throws Exception {
    assertAccepted(
        send("ACC-1", newKey(), "{\"amount\":10,\"currency\":\"EUR\"}"), "ACC-1", "110.00");
    assertAccepted(
        send("ACC-1", newKey(), "{\"amount\":10.5,\"currency\":\"EUR\"}"), "ACC-1", "120.50");
    assertBalance("ACC-1", "120.50");
  }

  @Test
  @DisplayName("FEAT-002 AC-22: a deposit without a key is rejected")
  void ac22_missingKey() throws Exception {
    assertRejected(deposit("ACC-1", null, "10.00"), 400, INVALID_KEY);
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-23: a key in an invalid format is rejected")
  void ac23_invalidKey() throws Exception {
    for (String key : new String[] {"", "k".repeat(65), "K_1", "K 1", "K.1", "\"K-1\"", "K,1"}) {
      assertRejected(deposit("ACC-1", key, "10.00"), 400, INVALID_KEY);
    }
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-23: edge - a key header sent twice is rejected")
  void ac23_edge_headerTwice() throws Exception {
    MockHttpServletResponse response =
        mvc.perform(
                post("/accounts/ACC-1/deposits")
                    .header("Idempotency-Key", newKey(), newKey())
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(json("10.00")))
            .andReturn()
            .getResponse();

    assertRejected(response, 400, INVALID_KEY);
    assertBalance("ACC-1", "100.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-24: a key of exactly 64 characters is accepted")
  void ac24_maxLengthKey() throws Exception {
    // A UUID keeps the key unused in the shared context; padded to exactly 64.
    String key = ("Ab9-" + UUID.randomUUID() + "-" + "z".repeat(64)).substring(0, 64);
    assertThat(key).hasSize(64);

    assertAccepted(deposit("ACC-1", key, "10.00"), "ACC-1", "110.00");
    assertBalance("ACC-1", "110.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-25: keys differing only in letter case are different keys")
  void ac25_keysAreCaseSensitive() throws Exception {
    String suffix = UUID.randomUUID().toString().toUpperCase();

    assertAccepted(deposit("ACC-1", "KEY-A-" + suffix, "10.00"), "ACC-1", "110.00");
    assertAccepted(deposit("ACC-1", ("KEY-A-" + suffix).toLowerCase(), "10.00"), "ACC-1", "120.00");
    assertBalance("ACC-1", "120.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-26: a repeat returns the original confirmation and is not counted")
  void ac26_repeat() throws Exception {
    String key = newKey();
    MockHttpServletResponse first = deposit("ACC-1", key, "10.00");
    assertAccepted(first, "ACC-1", "110.00");
    assertAccepted(deposit("ACC-1", newKey(), "25.00"), "ACC-1", "135.00");

    for (int i = 0; i < 3; i++) {
      MockHttpServletResponse repeat = deposit("ACC-1", key, "10.00");
      assertAccepted(repeat, "ACC-1", "110.00");
      assertThat(repeat.getContentAsString()).isEqualTo(first.getContentAsString());
    }
    assertBalance("ACC-1", "135.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-27: the same amount written differently is still a repeat")
  void ac27_sameAmountDifferentText() throws Exception {
    String key = newKey();
    assertAccepted(deposit("ACC-1", key, "10"), "ACC-1", "110.00");

    for (String same : new String[] {"10.00", "10.0", "010"}) {
      assertAccepted(deposit("ACC-1", key, same), "ACC-1", "110.00");
    }
    assertAccepted(
        send("ACC-1", key, "{\"amount\":10.00,\"currency\":\"EUR\"}"), "ACC-1", "110.00");
    assertBalance("ACC-1", "110.00");
  }

  @RepeatedTest(20)
  @DisplayName("FEAT-002 AC-28: simultaneous copies of one deposit count once")
  void ac28_simultaneousCopies() throws Exception {
    String key = newKey();

    List<MockHttpServletResponse> responses =
        atTheSameMoment(
            List.of(() -> deposit("ACC-1", key, "10.00"), () -> deposit("ACC-1", key, "10.00")));

    for (MockHttpServletResponse response : responses) {
      assertAccepted(response, "ACC-1", "110.00");
    }
    assertBalance("ACC-1", "110.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-28: edge - 32 simultaneous copies count once")
  void ac28_edge_manyCopies() throws Exception {
    String key = newKey();
    List<Callable<MockHttpServletResponse>> calls = new ArrayList<>();
    for (int i = 0; i < 32; i++) {
      calls.add(() -> deposit("ACC-1", key, "10.00"));
    }

    for (MockHttpServletResponse response : atTheSameMoment(calls)) {
      assertAccepted(response, "ACC-1", "110.00");
    }
    assertBalance("ACC-1", "110.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-29: a used key with a different amount is rejected")
  void ac29_differentAmount() throws Exception {
    String key = newKey();
    assertAccepted(deposit("ACC-1", key, "10.00"), "ACC-1", "110.00");

    assertRejected(deposit("ACC-1", key, "20.00"), 422, CONFLICT);
    assertRejected(deposit("ACC-1", key, "10.01"), 422, CONFLICT);
    assertBalance("ACC-1", "110.00");

    // The conflict leaves the original confirmation in place.
    assertAccepted(deposit("ACC-1", key, "10.00"), "ACC-1", "110.00");
    assertBalance("ACC-1", "110.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-30: a used key with a different account is rejected")
  void ac30_differentAccount() throws Exception {
    String key = newKey();
    assertAccepted(deposit("ACC-1", key, "10.00"), "ACC-1", "110.00");

    assertRejected(deposit("ACC-2", key, "10.00"), 422, CONFLICT);

    assertBalance("ACC-2", "250.50");
    assertBalance("ACC-1", "110.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-30: edge - a used key with an unknown account is a conflicting reuse")
  void ac30_edge_unknownAccountWithUsedKey() throws Exception {
    String key = newKey();
    assertAccepted(deposit("ACC-1", key, "10.00"), "ACC-1", "110.00");

    assertRejected(deposit("NOPE", key, "10.00"), 422, CONFLICT);
    assertRejected(deposit("acc-1", key, "10.00"), 422, CONFLICT);

    assertThat(repository.findById(new AccountId("NOPE"))).isEmpty();
    assertBalance("ACC-1", "110.00");
  }

  @RepeatedTest(20)
  @DisplayName("FEAT-002 AC-30: edge - one key on two accounts at once, only one is accepted")
  void ac30_edge_simultaneousAccounts() throws Exception {
    String key = newKey();

    List<MockHttpServletResponse> responses =
        atTheSameMoment(
            List.of(() -> deposit("ACC-1", key, "10.00"), () -> deposit("ACC-2", key, "10.00")));

    boolean firstWon = responses.get(0).getStatus() == 200;
    assertRejected(responses.get(firstWon ? 1 : 0), 422, CONFLICT);
    assertAccepted(
        responses.get(firstWon ? 0 : 1),
        firstWon ? "ACC-1" : "ACC-2",
        firstWon ? "110.00" : "260.50");
    assertBalance("ACC-1", firstWon ? "110.00" : "100.00");
    assertBalance("ACC-2", firstWon ? "250.50" : "260.50");
    restoreSampleBalances();
  }

  @RepeatedTest(20)
  @DisplayName("FEAT-002 AC-31: simultaneous different deposits with one key, one is accepted")
  void ac31_simultaneousDifferentDeposits() throws Exception {
    String key = newKey();

    List<MockHttpServletResponse> responses =
        atTheSameMoment(
            List.of(() -> deposit("ACC-1", key, "10.00"), () -> deposit("ACC-1", key, "25.00")));

    boolean firstWon = responses.get(0).getStatus() == 200;
    String balance = firstWon ? "110.00" : "125.00";
    assertAccepted(responses.get(firstWon ? 0 : 1), "ACC-1", balance);
    assertRejected(responses.get(firstWon ? 1 : 0), 422, CONFLICT);
    assertBalance("ACC-1", balance);
  }

  @Test
  @DisplayName("FEAT-002 AC-32: a rejected deposit does not use up its key")
  void ac32_rejectedKeyStaysFree() throws Exception {
    String key = newKey();
    assertRejected(deposit("ACC-1", key, "0.00"), 400, INVALID_AMOUNT);

    assertAccepted(deposit("ACC-1", key, "10.00"), "ACC-1", "110.00");
    assertBalance("ACC-1", "110.00");
  }

  @Test
  @DisplayName("FEAT-002 AC-32: edge - no kind of rejection uses up the key")
  void ac32_edge_everyRejectionKeepsKeyFree() throws Exception {
    String key = newKey();
    assertRejected(deposit("ACC-1", key, "10.005"), 400, INVALID_AMOUNT);
    assertRejected(send("ACC-1", key, "{\"amount\":\"10.00\"}"), 400, INVALID_CURRENCY);
    assertRejected(send("ACC-1", key, "garbled"), 400, GENERIC);
    assertRejected(deposit("AC_1", key, "10.00"), 400, INVALID_ID);
    assertRejected(deposit("NOPE", key, "10.00"), 404, NOT_FOUND);

    assertAccepted(deposit("ACC-1", key, "10.00"), "ACC-1", "110.00");
    assertBalance("ACC-1", "110.00");
  }
}
