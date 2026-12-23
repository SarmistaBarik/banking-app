package com.banking.app.api;

import static org.junit.jupiter.api.Named.named;
import static org.junit.jupiter.params.provider.Arguments.arguments;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.banking.app.application.DepositService;
import com.banking.app.domain.AcceptedDeposit;
import com.banking.app.domain.Deposit;
import com.banking.app.domain.Money;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.MethodSource;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

/** Proves each single fault gives its own detail against real Spring validation and Jackson. */
@WebMvcTest(DepositController.class)
@Import(RequestLimitsConfiguration.class)
class DepositControllerWebTest {

  private static final String VALID = "{\"amount\":\"10.00\",\"currency\":\"EUR\"}";

  @Autowired private MockMvc mvc;
  @MockitoBean private DepositService service;

  private ResultActions deposit(String id, String key, String body) throws Exception {
    var request =
        post("/accounts/{id}/deposits", id).contentType(MediaType.APPLICATION_JSON).content(body);
    if (key != null) {
      request.header("Idempotency-Key", key);
    }
    return mvc.perform(request);
  }

  private void expectRejected(ResultActions result, String detail) throws Exception {
    result.andExpect(status().isBadRequest()).andExpect(jsonPath("$.detail").value(detail));
    verifyNoInteractions(service);
  }

  private void echoBalance() {
    when(service.deposit(any()))
        .thenAnswer(
            call -> {
              Deposit deposit = call.getArgument(0);
              return new AcceptedDeposit(deposit, deposit.amount());
            });
  }

  @Test
  void shouldAnswerWithNoStore_whenValid() throws Exception {
    echoBalance();
    deposit("ACC-1", "KEY-A", VALID)
        .andExpect(status().isOk())
        .andExpect(header().string("Cache-Control", "no-store"))
        .andExpect(jsonPath("$.accountId").value("ACC-1"))
        .andExpect(jsonPath("$.balance").value(Money.of("10").amount().toPlainString()))
        .andExpect(jsonPath("$.currency").value("EUR"))
        .andExpect(jsonPath("$.length()").value(3));
  }

  @ParameterizedTest
  @CsvSource({
    "10,10.00",
    "10.5,10.50",
    "10.10,10.10",
    "123456789012345678.91,123456789012345678.91"
  })
  void shouldReadJsonNumberAsItsLiteralText(String written, String read) throws Exception {
    echoBalance();
    deposit("ACC-1", "KEY-A", "{\"amount\":" + written + ",\"currency\":\"EUR\"}")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.balance").value(read));
  }

  @ParameterizedTest
  @ValueSource(
      strings = {
        "\"ten\"",
        "\"-10\"",
        "-10",
        "\"10.005\"",
        "10.005",
        "10.500",
        "1e3",
        "\"1E+999999999\"",
        "\"+1\"",
        "\" 1\"",
        "\"\"",
        "null",
        "true",
        "\"0\"",
        "\"0.00\""
      })
  void shouldGiveAmountDetail(String amount) throws Exception {
    expectRejected(
        deposit("ACC-1", "KEY-A", "{\"amount\":" + amount + ",\"currency\":\"EUR\"}"),
        ApiExceptionHandler.INVALID_AMOUNT_DETAIL);
  }

  @ParameterizedTest
  @ValueSource(strings = {"{\"currency\":\"EUR\"}"})
  void shouldGiveAmountDetail_whenAmountMissing(String body) throws Exception {
    expectRejected(deposit("ACC-1", "KEY-A", body), ApiExceptionHandler.INVALID_AMOUNT_DETAIL);
  }

  @ParameterizedTest
  @ValueSource(
      strings = {
        "{\"amount\":\"10\",\"currency\":\"USD\"}",
        "{\"amount\":\"10\",\"currency\":\"eur\"}",
        "{\"amount\":\"10\",\"currency\":null}",
        "{\"amount\":\"10\"}"
      })
  void shouldGiveCurrencyDetail(String body) throws Exception {
    expectRejected(deposit("ACC-1", "KEY-A", body), ApiExceptionHandler.INVALID_CURRENCY_DETAIL);
  }

  @ParameterizedTest
  @ValueSource(strings = {"", "K_1", "KEY-A,KEY-A"})
  void shouldGiveKeyDetail_whenKeyMalformed(String key) throws Exception {
    expectRejected(deposit("ACC-1", key, VALID), ApiExceptionHandler.INVALID_KEY_DETAIL);
  }

  @Test
  void shouldGiveKeyDetail_whenKeyMissingTooLongOrSentTwice() throws Exception {
    expectRejected(deposit("ACC-1", null, VALID), ApiExceptionHandler.INVALID_KEY_DETAIL);
    expectRejected(deposit("ACC-1", "a".repeat(65), VALID), ApiExceptionHandler.INVALID_KEY_DETAIL);
    expectRejected(
        mvc.perform(
            post("/accounts/{id}/deposits", "ACC-1")
                .header("Idempotency-Key", "KEY-A", "KEY-B")
                .contentType(MediaType.APPLICATION_JSON)
                .content(VALID)),
        ApiExceptionHandler.INVALID_KEY_DETAIL);
  }

  @Test
  void shouldGiveIdentifierDetail_whenIdMalformed() throws Exception {
    expectRejected(deposit("AC_1", "KEY-A", VALID), ApiExceptionHandler.INVALID_ID_DETAIL);
  }

  @Test
  void shouldGiveGenericDetail_whenSeveralFaults() throws Exception {
    expectRejected(
        deposit("AC_1", "KEY-A", "{\"currency\":\"EUR\"}"), ApiExceptionHandler.GENERIC_DETAIL);
    expectRejected(deposit("ACC-1", "KEY-A", "{}"), ApiExceptionHandler.GENERIC_DETAIL);
  }

  @ParameterizedTest
  @ValueSource(strings = {"{\"amount\":", "", "null", "[]"})
  void shouldGiveGenericDetail_whenBodyUnreadable(String body) throws Exception {
    expectRejected(deposit("ACC-1", "KEY-A", body), ApiExceptionHandler.GENERIC_DETAIL);
  }

  static Stream<Arguments> bodiesThatAreNotOneCleanDocument() {
    return Stream.of(
        arguments(named("object followed by text", VALID + " garbage")),
        arguments(named("two objects", VALID + "{\"amount\":\"500.00\",\"currency\":\"EUR\"}")),
        arguments(named("small object with a 20 KB tail", VALID + "x".repeat(20_000))),
        arguments(named("small object with 20 KB of whitespace", VALID + " ".repeat(20_000))),
        arguments(
            named(
                "duplicate amount",
                "{\"amount\":\"10.00\",\"amount\":\"1000.00\",\"currency\":\"EUR\"}")),
        arguments(
            named(
                "duplicate currency",
                "{\"amount\":\"10.00\",\"currency\":\"USD\",\"currency\":\"EUR\"}")));
  }

  @ParameterizedTest(name = "FEAT-002 AC-19: {0}")
  @MethodSource("bodiesThatAreNotOneCleanDocument")
  void shouldGiveGenericDetail_whenBodyIsNotOneCleanDocument(String body) throws Exception {
    expectRejected(deposit("ACC-1", "KEY-A", body), ApiExceptionHandler.GENERIC_DETAIL);
  }

  @Test
  void shouldAccept_whenOnlyWhitespaceFollowsTheObject() throws Exception {
    echoBalance();
    deposit("ACC-1", "KEY-A", VALID + " \r\n\t ").andExpect(status().isOk());
  }

  @Test
  void shouldGiveGenericDetail_whenBodyTooLarge() throws Exception {
    String body = "{\"amount\":\"" + "1".repeat(20_000) + "\",\"currency\":\"EUR\"}";
    expectRejected(deposit("ACC-1", "KEY-A", body), ApiExceptionHandler.GENERIC_DETAIL);
  }

  @Test
  void shouldAccept_whenAmountHasThousandDigits() throws Exception {
    echoBalance();
    deposit("ACC-1", "KEY-A", "{\"amount\":\"" + "1".repeat(1_000) + "\",\"currency\":\"EUR\"}")
        .andExpect(status().isOk());
  }

  /** Jackson's own default limit for numbers (1,000 characters); strings are not affected. */
  @Test
  void shouldGiveGenericDetail_whenJsonNumberHasMoreThanThousandDigits() throws Exception {
    expectRejected(
        deposit("ACC-1", "KEY-A", "{\"amount\":" + "1".repeat(1_001) + ",\"currency\":\"EUR\"}"),
        ApiExceptionHandler.GENERIC_DETAIL);
  }

  @Test
  void shouldAnswer415_whenContentTypeIsNotJson() throws Exception {
    mvc.perform(
            post("/accounts/{id}/deposits", "ACC-1")
                .header("Idempotency-Key", "KEY-A")
                .contentType(MediaType.TEXT_PLAIN)
                .content(VALID))
        .andExpect(status().isUnsupportedMediaType())
        .andExpect(jsonPath("$.detail").value(ApiExceptionHandler.GENERIC_DETAIL));
  }
}
