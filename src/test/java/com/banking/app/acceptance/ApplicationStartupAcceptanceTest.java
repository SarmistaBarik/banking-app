package com.banking.app.acceptance;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@AutoConfigureMockMvc
class ApplicationStartupAcceptanceTest {

  @Autowired private TestRestTemplate rest;

  @Test
  @DisplayName("AC-1: service starts with default configuration and accepts requests")
  void ac1_startsAndAcceptsRequests() {
    ResponseEntity<String> response = rest.getForEntity("/actuator/health", String.class);
    assertThat(response.getStatusCode().is2xxSuccessful()).isTrue();
  }

  @Test
  @DisplayName("AC-2: health reports UP and nothing else")
  void ac2_healthIsUpWithoutDetails() throws Exception {
    ResponseEntity<String> response = rest.getForEntity("/actuator/health", String.class);
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.OK);
    org.skyscreamer.jsonassert.JSONAssert.assertEquals(
        "{\"status\":\"UP\"}", response.getBody(), true);
  }

  @Test
  @DisplayName("AC-3: no operational information other than health is available")
  void ac3_otherActuatorEndpointsDoNotExist() {
    for (String path :
        new String[] {
          "/actuator",
          "/actuator/env",
          "/actuator/info",
          "/actuator/beans",
          "/actuator/metrics",
          "/actuator/configprops",
          "/actuator/heapdump",
          "/actuator/health/liveness",
          "/actuator/health/db"
        }) {
      ResponseEntity<String> response = rest.getForEntity(path, String.class);
      String body = String.valueOf(response.getBody());
      if (path.startsWith("/actuator/health/")) {
        // health sub-paths must not disclose component details either, and are plain 404 problems
        assertThat(response.getStatusCode()).as(path).isEqualTo(HttpStatus.NOT_FOUND);
        assertThat(String.valueOf(response.getHeaders().getContentType()))
            .as(path)
            .startsWith("application/problem+json");
        assertThat(body).doesNotContain("components", "details", "diskSpace", "ping");
        continue;
      }
      assertThat(response.getStatusCode()).as(path).isEqualTo(HttpStatus.NOT_FOUND);
      assertThat(body)
          .as(path)
          .doesNotContain(
              "spring.application", "banking-app", "java.version", "systemProperties", "trace");
    }
  }

  @Test
  @DisplayName("AC-3: edge - POST to health and env is not served")
  void ac3_edge_postDoesNotLeak() {
    ResponseEntity<String> response = rest.postForEntity("/actuator/env", null, String.class);
    assertThat(response.getStatusCode().is2xxSuccessful()).isFalse();
    assertThat(String.valueOf(response.getBody())).doesNotContain("systemProperties");
  }

  @Test
  @DisplayName("AC-12: edge - real HTTP 405 carries Allow header and generic problem body")
  void ac12_edge_realHttp405() {
    ResponseEntity<String> response =
        rest.exchange(
            "/accounts/ACC-1",
            org.springframework.http.HttpMethod.DELETE,
            org.springframework.http.HttpEntity.EMPTY,
            String.class);
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.METHOD_NOT_ALLOWED);
    assertThat(response.getHeaders().getAllow())
        .contains(org.springframework.http.HttpMethod.GET)
        .doesNotContain(org.springframework.http.HttpMethod.DELETE);
    assertThat(response.getBody())
        .contains("The requested action is not supported for this resource.")
        .doesNotContain("Method 'DELETE'", "org.springframework");
  }

  @Test
  @DisplayName("AC-9: edge - real HTTP percent-encoded invalid id is 400 not 404")
  void ac9_edge_realHttpInvalidId() {
    ResponseEntity<String> response =
        rest.getForEntity(java.net.URI.create("/accounts/AC%5F1"), String.class);
    assertThat(response.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
    assertThat(response.getBody()).contains("The account identifier is invalid");
  }
}
