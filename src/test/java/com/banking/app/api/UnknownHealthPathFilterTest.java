package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;

import jakarta.servlet.FilterChain;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

class UnknownHealthPathFilterTest {

  private final UnknownHealthPathFilter filter = new UnknownHealthPathFilter();

  private MockHttpServletResponse call(String uri, FilterChain chain) throws Exception {
    MockHttpServletResponse response = new MockHttpServletResponse();
    filter.doFilter(new MockHttpServletRequest("GET", uri), response, chain);
    return response;
  }

  @Test
  void unknownHealthSubPathGetsGeneric404Problem() throws Exception {
    MockFilterChain chain = new MockFilterChain();
    MockHttpServletResponse response = call("/actuator/health/liveness", chain);

    assertThat(response.getStatus()).isEqualTo(404);
    assertThat(response.getContentType()).startsWith("application/problem+json");
    assertThat(response.getContentAsString())
        .contains("\"status\":404")
        .contains(ApiExceptionHandler.UNKNOWN_RESOURCE_DETAIL);
    assertThat(chain.getRequest()).isNull();
  }

  @Test
  void healthItselfAndOtherPathsPassThrough() throws Exception {
    for (String uri : new String[] {"/actuator/health", "/actuator/health/", "/accounts/ACC-1"}) {
      MockFilterChain chain = new MockFilterChain();
      MockHttpServletResponse response = call(uri, chain);

      assertThat(chain.getRequest()).as(uri).isNotNull();
      assertThat(response.getContentAsString()).as(uri).isEmpty();
    }
  }
}
