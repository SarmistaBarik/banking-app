package com.banking.app.acceptance;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.banking.app.api.AccountController;
import com.banking.app.api.ApiExceptionHandler;
import com.banking.app.application.AccountQueryService;
import com.banking.app.domain.AccountId;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

@WebMvcTest(AccountController.class)
@Import(ApiExceptionHandler.class)
class UnexpectedFailureAcceptanceTest {

  @Autowired private MockMvc mvc;
  @MockitoBean private AccountQueryService service;

  @Test
  @DisplayName("AC-13: unexpected failure yields a generic 500 with no internals")
  void ac13_unexpectedFailureDoesNotLeak() throws Exception {
    when(service.getAccount(any(AccountId.class)))
        .thenThrow(new IllegalStateException("secret-internal-text com.banking.app.Internal"));

    MvcResult result =
        mvc.perform(get("/accounts/ACC-1"))
            .andExpect(status().isInternalServerError())
            .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
            .andExpect(jsonPath("$.detail").value("An unexpected error occurred."))
            .andReturn();
    assertThat(result.getResponse().getContentAsString())
        .doesNotContain(
            "secret-internal-text",
            "IllegalStateException",
            "com.banking",
            "at ",
            "trace",
            "exception");
  }

  @Test
  @DisplayName("FEAT-001 AC-12: unexpected failure during a balance check does not leak internals")
  void feat001Ac12_balanceFailureDoesNotLeak() throws Exception {
    when(service.getAccount(any(AccountId.class)))
        .thenThrow(new IllegalStateException("secret-internal-text com.banking.app.Internal"));

    MvcResult result =
        mvc.perform(get("/accounts/ACC-1/balance"))
            .andExpect(status().isInternalServerError())
            .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
            .andExpect(jsonPath("$.detail").value("An unexpected error occurred."))
            .andReturn();
    assertThat(result.getResponse().getContentAsString())
        .doesNotContain(
            "secret-internal-text",
            "IllegalStateException",
            "com.banking",
            "at ",
            "trace",
            "exception",
            "amount",
            "currency");
  }

  @Test
  @DisplayName("AC-13: edge - an Error-free RuntimeException with null message is also generic")
  void ac13_edge_nullMessage() throws Exception {
    when(service.getAccount(any(AccountId.class))).thenThrow(new NullPointerException());
    MvcResult result =
        mvc.perform(get("/accounts/ACC-1")).andExpect(status().isInternalServerError()).andReturn();
    assertThat(result.getResponse().getContentAsString())
        .contains("An unexpected error occurred.")
        .doesNotContain("NullPointer");
  }
}
