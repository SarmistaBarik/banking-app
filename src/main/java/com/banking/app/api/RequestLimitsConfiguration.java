package com.banking.app.api;

import com.fasterxml.jackson.core.StreamReadConstraints;
import org.springframework.boot.autoconfigure.jackson.Jackson2ObjectMapperBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** Technical limit on request bodies, which also bounds the size of an amount (BR-15). */
@Configuration(proxyBeanMethods = false)
public class RequestLimitsConfiguration {

  // Jackson checks this each time it refills its buffer, so it is not exact to the byte.
  static final long MAX_DOCUMENT_BYTES = 8192;

  @Bean
  Jackson2ObjectMapperBuilderCustomizer requestSizeLimit() {
    return builder ->
        builder.postConfigurer(
            mapper ->
                mapper
                    .getFactory()
                    .setStreamReadConstraints(
                        StreamReadConstraints.builder()
                            .maxDocumentLength(MAX_DOCUMENT_BYTES)
                            .build()));
  }
}
