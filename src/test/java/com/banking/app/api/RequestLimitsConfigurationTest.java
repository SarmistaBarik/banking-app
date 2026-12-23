package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.fasterxml.jackson.core.exc.StreamConstraintsException;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import org.junit.jupiter.api.Test;
import org.springframework.http.converter.json.Jackson2ObjectMapperBuilder;

class RequestLimitsConfigurationTest {

  private final ObjectMapper mapper = mapper();

  private static ObjectMapper mapper() {
    Jackson2ObjectMapperBuilder builder = new Jackson2ObjectMapperBuilder();
    new RequestLimitsConfiguration().requestSizeLimit().customize(builder);
    return builder.build();
  }

  /** A JSON document of exactly the given number of bytes. */
  private static InputStream document(int bytes) {
    String json = "{\"a\":\"" + "x".repeat(bytes - 8) + "\"}";
    return new ByteArrayInputStream(json.getBytes(StandardCharsets.UTF_8));
  }

  @Test
  void shouldAccept8KiB() throws Exception {
    assertThat(mapper.readTree(document(8_192)).get("a").asText()).hasSize(8_184);
  }

  @Test
  void shouldRefuseLargeDocuments() {
    for (int bytes : new int[] {16_500, 20_000}) {
      assertThatThrownBy(() -> mapper.readTree(document(bytes)))
          .isInstanceOf(StreamConstraintsException.class);
    }
  }
}
