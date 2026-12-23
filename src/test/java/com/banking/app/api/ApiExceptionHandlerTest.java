package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountNotFoundException;
import com.banking.app.domain.DepositKeyConflictException;
import com.banking.app.domain.InvalidAccountIdException;
import com.banking.app.domain.InvalidAmountException;
import com.banking.app.domain.InvalidDepositKeyException;
import java.io.IOException;
import java.util.Arrays;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.core.MethodParameter;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.validation.FieldError;
import org.springframework.validation.method.ParameterErrors;
import org.springframework.validation.method.ParameterValidationResult;
import org.springframework.web.HttpRequestMethodNotSupportedException;
import org.springframework.web.context.request.ServletWebRequest;
import org.springframework.web.method.annotation.HandlerMethodValidationException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

@ExtendWith(OutputCaptureExtension.class)
class ApiExceptionHandlerTest {

  private final ApiExceptionHandler handler = new ApiExceptionHandler();
  private final ServletWebRequest request =
      new ServletWebRequest(new MockHttpServletRequest("GET", "/accounts/x"));

  private static ProblemDetail body(ResponseEntity<?> response) {
    assertThat(response.getBody()).isInstanceOf(ProblemDetail.class);
    return (ProblemDetail) response.getBody();
  }

  private static ParameterValidationResult parameter(String name) {
    MethodParameter parameter = mock(MethodParameter.class);
    when(parameter.getParameterName()).thenReturn(name);
    ParameterValidationResult result = mock(ParameterValidationResult.class);
    when(result.getMethodParameter()).thenReturn(parameter);
    return result;
  }

  private static ParameterErrors bodyFields(String... fields) {
    ParameterErrors errors = mock(ParameterErrors.class);
    List<FieldError> fieldErrors =
        Arrays.stream(fields).map(f -> new FieldError("request", f, "internal text")).toList();
    when(errors.getFieldErrors()).thenReturn(fieldErrors);
    return errors;
  }

  private static HandlerMethodValidationException validation(ParameterValidationResult... results) {
    HandlerMethodValidationException ex = mock(HandlerMethodValidationException.class);
    when(ex.getParameterValidationResults()).thenReturn(List.of(results));
    return ex;
  }

  private String validationDetail(ParameterValidationResult... results) {
    HttpStatusCode status = HttpStatus.BAD_REQUEST;
    ResponseEntity<Object> response =
        handler.handleHandlerMethodValidationException(
            validation(results), new HttpHeaders(), status, request);
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
    return body(response).getDetail();
  }

  private static MockHttpServletResponse committed() {
    MockHttpServletResponse response = new MockHttpServletResponse();
    response.setCommitted(true);
    return response;
  }

  @Test
  void shouldReturn404FixedDetail_whenAccountNotFound() {
    ResponseEntity<ProblemDetail> response =
        handler.handleAccountNotFound(new AccountNotFoundException(new AccountId("ACC-1")));
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.NOT_FOUND);
    assertThat(response.getBody().getDetail()).isEqualTo("The account was not found.");
  }

  @Test
  void shouldReturn400FixedDetail_whenInvalidId() {
    ResponseEntity<ProblemDetail> response =
        handler.handleInvalidAccountId(new InvalidAccountIdException());
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
    assertThat(response.getBody().getDetail()).isEqualTo(ApiExceptionHandler.INVALID_ID_DETAIL);
  }

  @Test
  void shouldReturn400AmountDetail_whenInvalidAmount() {
    ResponseEntity<ProblemDetail> response =
        handler.handleInvalidAmount(new InvalidAmountException());
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
    assertThat(response.getBody().getDetail())
        .isEqualTo(
            "The amount is invalid. It must be a plain number greater than zero with at most 2"
                + " decimal places.");
  }

  @Test
  void shouldReturn400KeyDetail_whenInvalidDepositKey() {
    ResponseEntity<ProblemDetail> response =
        handler.handleInvalidDepositKey(new InvalidDepositKeyException());
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
    assertThat(response.getBody().getDetail())
        .isEqualTo(
            "The Idempotency-Key header is invalid. It must be 1 to 64 letters, digits or"
                + " hyphens.");
  }

  @Test
  void shouldReturn422_whenDepositKeyConflicts() {
    ResponseEntity<ProblemDetail> response =
        handler.handleDepositKeyConflict(new DepositKeyConflictException());
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.UNPROCESSABLE_ENTITY);
    assertThat(response.getBody().getDetail())
        .isEqualTo("The idempotency key was already used for a different deposit.");
  }

  @Test
  void shouldReturn500WithoutMessage_whenUnexpected() {
    ResponseEntity<ProblemDetail> response =
        handler.handleUnexpected(
            new IllegalStateException("secret-internal-text"), new MockHttpServletResponse());
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.INTERNAL_SERVER_ERROR);
    assertThat(response.getBody().getDetail()).isEqualTo("An unexpected error occurred.");
    assertThat(response.getBody().toString()).doesNotContain("secret-internal-text");
  }

  @Test
  void shouldReturnNullWithoutErrorLog_whenClientDisconnectedAndCommitted(CapturedOutput output) {
    ResponseEntity<ProblemDetail> response =
        handler.handleUnexpected(new IOException("Broken pipe"), committed());
    assertThat(response).isNull();
    assertThat(output.getAll()).doesNotContain("ERROR");
  }

  @Test
  void shouldReturn500AndLog_whenDisconnectLikeFailureButNotCommitted(CapturedOutput output) {
    ResponseEntity<ProblemDetail> response =
        handler.handleUnexpected(new IOException("Broken pipe"), new MockHttpServletResponse());
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.INTERNAL_SERVER_ERROR);
    assertThat(output.getAll()).contains("ERROR");
  }

  @Test
  void shouldLogAndReturn500_whenCommittedButNotADisconnect(CapturedOutput output) {
    ResponseEntity<ProblemDetail> response =
        handler.handleUnexpected(new IllegalStateException("boom"), committed());
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.INTERNAL_SERVER_ERROR);
    assertThat(output.getAll()).contains("ERROR");
  }

  @Test
  void shouldReturnNullButLog_when5xxAndResponseCommitted(CapturedOutput output) {
    ServletWebRequest committedRequest =
        new ServletWebRequest(new MockHttpServletRequest("GET", "/accounts/x"), committed());
    ResponseEntity<Object> response =
        handler.handleExceptionInternal(
            new IllegalStateException("boom"),
            null,
            new HttpHeaders(),
            HttpStatus.INTERNAL_SERVER_ERROR,
            committedRequest);
    assertThat(response).isNull();
    assertThat(output.getAll()).contains("Unexpected framework error while handling request");
  }

  @Test
  void shouldReplaceDetail_when404FromSpring() throws Exception {
    NoResourceFoundException ex = new NoResourceFoundException(HttpMethod.GET, "does-not-exist");
    ResponseEntity<Object> response = handler.handleException(ex, request);
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.NOT_FOUND);
    assertThat(body(response).getDetail()).isEqualTo("The requested resource does not exist.");
  }

  @Test
  void shouldReplaceDetail_when405FromSpring() throws Exception {
    HttpRequestMethodNotSupportedException ex =
        new HttpRequestMethodNotSupportedException("DELETE");
    ResponseEntity<Object> response = handler.handleException(ex, request);
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.METHOD_NOT_ALLOWED);
    assertThat(body(response).getDetail())
        .isEqualTo("The requested action is not supported for this resource.");
  }

  @Test
  void shouldUseGenericDetail_whenOther4xx() {
    ProblemDetail pd = ProblemDetail.forStatusAndDetail(HttpStatus.BAD_REQUEST, "internal text");
    ResponseEntity<Object> response =
        handler.handleExceptionInternal(
            new IllegalArgumentException("x"),
            pd,
            new HttpHeaders(),
            HttpStatus.BAD_REQUEST,
            request);
    assertThat(body(response).getDetail()).isEqualTo("The request could not be processed.");
  }

  @Test
  void shouldKeepNonProblemBody_whenHandledInternally() {
    ResponseEntity<Object> response =
        handler.handleExceptionInternal(
            new IllegalArgumentException("x"),
            null,
            new HttpHeaders(),
            HttpStatus.BAD_REQUEST,
            request);
    assertThat(response.getBody()).isNull();
  }

  @Test
  void shouldFixDetailClearPropertiesAndLogOnce_when500FromFramework(CapturedOutput output) {
    ProblemDetail pd =
        ProblemDetail.forStatusAndDetail(HttpStatus.INTERNAL_SERVER_ERROR, "internal text");
    pd.setProperty("leak", "secret");
    ResponseEntity<Object> response =
        handler.handleExceptionInternal(
            new IllegalStateException("boom"),
            pd,
            new HttpHeaders(),
            HttpStatus.INTERNAL_SERVER_ERROR,
            request);
    assertThat(body(response).getDetail()).isEqualTo(ApiExceptionHandler.UNEXPECTED_DETAIL);
    assertThat(body(response).getProperties()).isNull();
    assertThat(output.getAll()).contains("Unexpected framework error while handling request");
    assertThat(output.getAll().split("Unexpected framework error while handling request", -1))
        .hasSize(2);
  }

  @Test
  void shouldUseGenericDetail_when503FromFramework() {
    ProblemDetail pd =
        ProblemDetail.forStatusAndDetail(HttpStatus.SERVICE_UNAVAILABLE, "internal text");
    ResponseEntity<Object> response =
        handler.handleExceptionInternal(
            new IllegalStateException("boom"),
            pd,
            new HttpHeaders(),
            HttpStatus.SERVICE_UNAVAILABLE,
            request);
    assertThat(body(response).getDetail()).isEqualTo(ApiExceptionHandler.GENERIC_DETAIL);
  }

  @Test
  void shouldReturnParameterDetail_whenValidationFailsOnOneParameter() {
    assertThat(validationDetail(parameter("id"))).isEqualTo(ApiExceptionHandler.INVALID_ID_DETAIL);
    assertThat(validationDetail(parameter("idempotencyKey")))
        .isEqualTo(ApiExceptionHandler.INVALID_KEY_DETAIL);
  }

  @Test
  void shouldReturnFieldDetail_whenValidationFailsOnOneBodyField() {
    assertThat(validationDetail(bodyFields("amount")))
        .isEqualTo(ApiExceptionHandler.INVALID_AMOUNT_DETAIL);
    assertThat(validationDetail(bodyFields("currency")))
        .isEqualTo(ApiExceptionHandler.INVALID_CURRENCY_DETAIL);
    assertThat(validationDetail(bodyFields("amount", "amount")))
        .isEqualTo(ApiExceptionHandler.INVALID_AMOUNT_DETAIL);
  }

  @Test
  void shouldReturnGenericDetail_whenSeveralOrUnknownFaults() {
    assertThat(validationDetail(parameter("id"), bodyFields("amount")))
        .isEqualTo(ApiExceptionHandler.GENERIC_DETAIL);
    assertThat(validationDetail(bodyFields("amount", "currency")))
        .isEqualTo(ApiExceptionHandler.GENERIC_DETAIL);
    assertThat(validationDetail(parameter("other"))).isEqualTo(ApiExceptionHandler.GENERIC_DETAIL);
    assertThat(validationDetail()).isEqualTo(ApiExceptionHandler.GENERIC_DETAIL);
  }
}
