package com.banking.app.api;

import com.banking.app.domain.AccountNotFoundException;
import com.banking.app.domain.DepositKeyConflictException;
import com.banking.app.domain.InvalidAccountIdException;
import com.banking.app.domain.InvalidAmountException;
import com.banking.app.domain.InvalidDepositKeyException;
import jakarta.servlet.http.HttpServletResponse;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.validation.FieldError;
import org.springframework.validation.method.ParameterErrors;
import org.springframework.validation.method.ParameterValidationResult;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.context.request.WebRequest;
import org.springframework.web.method.annotation.HandlerMethodValidationException;
import org.springframework.web.servlet.mvc.method.annotation.ResponseEntityExceptionHandler;
import org.springframework.web.util.DisconnectedClientHelper;

/** Maps every failure to a Problem Details body with a fixed, generic detail (BR-5). */
@RestControllerAdvice
public class ApiExceptionHandler extends ResponseEntityExceptionHandler {

  static final String INVALID_ID_DETAIL =
      "The account identifier is invalid. It must be 1 to 64 letters, digits or hyphens.";
  static final String NOT_FOUND_DETAIL = "The account was not found.";
  static final String UNKNOWN_RESOURCE_DETAIL = "The requested resource does not exist.";
  static final String METHOD_DETAIL = "The requested action is not supported for this resource.";
  static final String GENERIC_DETAIL = "The request could not be processed.";
  static final String UNEXPECTED_DETAIL = "An unexpected error occurred.";
  static final String INVALID_AMOUNT_DETAIL =
      "The amount is invalid. It must be a plain number greater than zero with at most 2 decimal"
          + " places.";
  static final String INVALID_CURRENCY_DETAIL = "The currency is invalid. It must be EUR.";
  static final String INVALID_KEY_DETAIL =
      "The Idempotency-Key header is invalid. It must be 1 to 64 letters, digits or hyphens.";
  static final String KEY_CONFLICT_DETAIL =
      "The idempotency key was already used for a different deposit.";

  /** Validation detail by parameter or body field name. */
  private static final Map<String, String> VALIDATION_DETAILS =
      Map.of(
          "id", INVALID_ID_DETAIL,
          "idempotencyKey", INVALID_KEY_DETAIL,
          "amount", INVALID_AMOUNT_DETAIL,
          "currency", INVALID_CURRENCY_DETAIL);

  private static final Logger LOG = LoggerFactory.getLogger(ApiExceptionHandler.class);

  @ExceptionHandler(AccountNotFoundException.class)
  ResponseEntity<ProblemDetail> handleAccountNotFound(AccountNotFoundException ex) {
    return problem(HttpStatus.NOT_FOUND, NOT_FOUND_DETAIL);
  }

  @ExceptionHandler(InvalidAccountIdException.class)
  ResponseEntity<ProblemDetail> handleInvalidAccountId(InvalidAccountIdException ex) {
    return problem(HttpStatus.BAD_REQUEST, INVALID_ID_DETAIL);
  }

  @ExceptionHandler(InvalidAmountException.class)
  ResponseEntity<ProblemDetail> handleInvalidAmount(InvalidAmountException ex) {
    return problem(HttpStatus.BAD_REQUEST, INVALID_AMOUNT_DETAIL);
  }

  @ExceptionHandler(InvalidDepositKeyException.class)
  ResponseEntity<ProblemDetail> handleInvalidDepositKey(InvalidDepositKeyException ex) {
    return problem(HttpStatus.BAD_REQUEST, INVALID_KEY_DETAIL);
  }

  @ExceptionHandler(DepositKeyConflictException.class)
  ResponseEntity<ProblemDetail> handleDepositKeyConflict(DepositKeyConflictException ex) {
    return problem(HttpStatus.UNPROCESSABLE_ENTITY, KEY_CONFLICT_DETAIL);
  }

  @ExceptionHandler(Exception.class)
  ResponseEntity<ProblemDetail> handleUnexpected(Exception ex, HttpServletResponse response) {
    // Only a committed response can be left alone: otherwise the client would get an empty 200.
    if (response.isCommitted() && DisconnectedClientHelper.isClientDisconnectedException(ex)) {
      LOG.debug("Client disconnected while the response was written");
      return null;
    }
    LOG.error("Unexpected error while handling request", ex);
    return problem(HttpStatus.INTERNAL_SERVER_ERROR, UNEXPECTED_DETAIL);
  }

  @Override
  protected ResponseEntity<Object> handleHandlerMethodValidationException(
      HandlerMethodValidationException ex,
      HttpHeaders headers,
      HttpStatusCode status,
      WebRequest request) {
    Set<String> details =
        ex.getParameterValidationResults().stream()
            .flatMap(ApiExceptionHandler::failedNames)
            .map(name -> VALIDATION_DETAILS.getOrDefault(name, GENERIC_DETAIL))
            .collect(Collectors.toSet());
    ProblemDetail body =
        ProblemDetail.forStatusAndDetail(
            HttpStatus.BAD_REQUEST,
            details.size() == 1 ? details.iterator().next() : GENERIC_DETAIL);
    return ResponseEntity.status(HttpStatus.BAD_REQUEST).headers(headers).body(body);
  }

  /** The body field names for a validated request body, otherwise the parameter name. */
  private static Stream<String> failedNames(ParameterValidationResult result) {
    if (result instanceof ParameterErrors errors) {
      return errors.getFieldErrors().stream().map(FieldError::getField);
    }
    return Stream.of(String.valueOf(result.getMethodParameter().getParameterName()));
  }

  @Override
  protected ResponseEntity<Object> handleExceptionInternal(
      Exception ex,
      Object body,
      HttpHeaders headers,
      HttpStatusCode statusCode,
      WebRequest request) {
    ResponseEntity<Object> response =
        super.handleExceptionInternal(ex, body, headers, statusCode, request);
    // The superclass returns null when the response is already committed.
    if (response != null && response.getBody() instanceof ProblemDetail problem) {
      problem.setDetail(fixedDetail(statusCode));
      problem.setProperties(null);
    }
    if (statusCode.is5xxServerError()) {
      LOG.error("Unexpected framework error while handling request", ex);
    }
    return response;
  }

  private static String fixedDetail(HttpStatusCode status) {
    return switch (status.value()) {
      case 404 -> UNKNOWN_RESOURCE_DETAIL;
      case 405 -> METHOD_DETAIL;
      case 500 -> UNEXPECTED_DETAIL;
      default -> GENERIC_DETAIL;
    };
  }

  private static ResponseEntity<ProblemDetail> problem(HttpStatus status, String detail) {
    return ResponseEntity.status(status).body(ProblemDetail.forStatusAndDetail(status, detail));
  }
}
