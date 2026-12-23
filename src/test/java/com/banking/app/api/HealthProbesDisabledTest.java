package com.banking.app.api;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.actuate.health.HealthEndpointGroups;
import org.springframework.boot.test.context.SpringBootTest;

/**
 * Kubernetes must not switch the probe groups on: UnknownHealthPathFilter assumes there are none.
 * Checked on the groups themselves, because the filter would hide them from an HTTP test.
 */
@SpringBootTest(properties = "spring.main.cloud-platform=kubernetes")
class HealthProbesDisabledTest {

  @Autowired private HealthEndpointGroups groups;

  @Test
  void shouldDefineNoHealthGroups_onKubernetes() {
    assertThat(groups.getNames()).isEmpty();
  }
}
