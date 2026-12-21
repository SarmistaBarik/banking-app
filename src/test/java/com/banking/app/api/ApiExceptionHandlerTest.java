package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountNotFoundException;
import com.banking.app.domain.InvalidAccountIdException;
import java.io.IOException;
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

  private static HandlerMethodValidationException validationOn(String... parameterNames) {
    HandlerMethodValidationException ex = mock(HandlerMethodValidationException.class);
    List<org.springframework.validation.method.ParameterValidationResult> results =
        java.util.Arrays.stream(parameterNames)
            .map(
                name -> {
                  MethodParameter parameter = mock(MethodParameter.class);
                  when(parameter.getParameterName()).thenReturn(name);
                  var result =
                      mock(org.springframework.validation.method.ParameterValidationResult.class);
                  when(result.getMethodParameter()).thenReturn(parameter);
                  return result;
                })
            .toList();
    when(ex.getParameterValidationResults()).thenReturn(results);
    return ex;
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
  void shouldReturn500WithoutMessage_whenUnexpected() {
    ResponseEntity<ProblemDetail> response =
        handler.handleUnexpected(new IllegalStateException("secret-internal-text"));
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.INTERNAL_SERVER_ERROR);
    assertThat(response.getBody().getDetail()).isEqualTo("An unexpected error occurred.");
    assertThat(response.getBody().toString()).doesNotContain("secret-internal-text");
  }

  @Test
  void shouldReturnNullWithoutErrorLog_whenClientDisconnected(CapturedOutput output) {
    ResponseEntity<ProblemDetail> response =
        handler.handleUnexpected(new IOException("Broken pipe"));
    assertThat(response).isNull();
    assertThat(output.getAll()).doesNotContain("ERROR");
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
  void shouldReturn400IdentifierDetail_whenValidationFailsOnId() {
    HttpStatusCode status = HttpStatus.BAD_REQUEST;
    ResponseEntity<Object> response =
        handler.handleHandlerMethodValidationException(
            validationOn("id"), new HttpHeaders(), status, request);
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
    assertThat(body(response).getDetail()).isEqualTo(ApiExceptionHandler.INVALID_ID_DETAIL);
  }

  @Test
  void shouldReturnGenericDetail_whenValidationFailsOnAnotherParameter() {
    HttpStatusCode status = HttpStatus.BAD_REQUEST;
    ResponseEntity<Object> response =
        handler.handleHandlerMethodValidationException(
            validationOn("id", "amount"), new HttpHeaders(), status, request);
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
    assertThat(body(response).getDetail()).isEqualTo(ApiExceptionHandler.GENERIC_DETAIL);
  }
}
