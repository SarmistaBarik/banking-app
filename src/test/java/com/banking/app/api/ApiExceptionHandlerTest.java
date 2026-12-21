package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;

import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountNotFoundException;
import com.banking.app.domain.InvalidAccountIdException;
import org.junit.jupiter.api.Test;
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

class ApiExceptionHandlerTest {

  private final ApiExceptionHandler handler = new ApiExceptionHandler();
  private final ServletWebRequest request =
      new ServletWebRequest(new MockHttpServletRequest("GET", "/accounts/x"));

  private static ProblemDetail body(ResponseEntity<?> response) {
    assertThat(response.getBody()).isInstanceOf(ProblemDetail.class);
    return (ProblemDetail) response.getBody();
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
  void shouldUseGenericDetail_whenOther4xx() throws Exception {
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
  void shouldKeepNonProblemBody_whenHandledInternally() throws Exception {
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
  void shouldReturn400IdentifierDetail_whenMethodValidationFails() {
    HandlerMethodValidationException ex =
        org.mockito.Mockito.mock(HandlerMethodValidationException.class);
    HttpStatusCode status = HttpStatus.BAD_REQUEST;
    ResponseEntity<Object> response =
        handler.handleHandlerMethodValidationException(ex, new HttpHeaders(), status, request);
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
    assertThat(body(response).getDetail()).isEqualTo(ApiExceptionHandler.INVALID_ID_DETAIL);
  }
}
