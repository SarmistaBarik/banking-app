package com.banking.app.api;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Answers unknown health sub-paths (for example {@code /actuator/health/liveness}) with the same
 * 404 Problem Details body as every other unknown path. The actuator endpoint returns an empty 404
 * for them without raising an exception, so the exception handler never sees it. No health groups
 * are configured, so every sub-path below {@code /actuator/health/} is unknown.
 */
@Component
class UnknownHealthPathFilter extends OncePerRequestFilter {

  static final String HEALTH_PREFIX = "/actuator/health/";

  static final String BODY =
      "{\"type\":\"about:blank\",\"title\":\"Not Found\",\"status\":404,\"detail\":\""
          + ApiExceptionHandler.UNKNOWN_RESOURCE_DETAIL
          + "\"}";

  @Override
  protected boolean shouldNotFilter(HttpServletRequest request) {
    String path = request.getRequestURI();
    return !path.startsWith(HEALTH_PREFIX) || path.length() == HEALTH_PREFIX.length();
  }

  @Override
  protected void doFilterInternal(
      HttpServletRequest request, HttpServletResponse response, FilterChain chain)
      throws ServletException, IOException {
    response.setStatus(HttpServletResponse.SC_NOT_FOUND);
    response.setContentType("application/problem+json");
    response.setCharacterEncoding(StandardCharsets.UTF_8.name());
    response.getWriter().write(BODY);
  }
}
