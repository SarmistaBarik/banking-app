package com.banking.app.acceptance;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@AutoConfigureMockMvc
class ErrorHandlingAcceptanceTest {

  @Autowired private MockMvc mvc;
  @Autowired private AccountRepository repository;

  @BeforeEach
  void seed() {
    repository.save(new Account(new AccountId("ACC-1")));
  }

  @Test
  @DisplayName("AC-12: unknown address is reported as not existing, generically")
  void ac12_unknownAddress() throws Exception {
    MvcResult result =
        mvc.perform(get("/does-not-exist"))
            .andExpect(status().isNotFound())
            .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
            .andExpect(jsonPath("$.detail").value("The requested resource does not exist."))
            .andReturn();
    assertThat(result.getResponse().getContentAsString())
        .doesNotContain("static resource", "No static", "org.springframework", "trace");
  }

  @Test
  @DisplayName("AC-12: unsupported action on an account is reported as not supported, generically")
  void ac12_unsupportedAction() throws Exception {
    MvcResult result =
        mvc.perform(delete("/accounts/ACC-1"))
            .andExpect(status().isMethodNotAllowed())
            .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
            .andExpect(
                jsonPath("$.detail")
                    .value("The requested action is not supported for this resource."))
            .andReturn();
    assertThat(result.getResponse().getContentAsString())
        .doesNotContain("Method 'DELETE'", "org.springframework", "trace");
  }

  @Test
  @DisplayName("AC-12: edge - POST and PUT on an account and on the collection are not supported")
  void ac12_edge_otherMethods() throws Exception {
    mvc.perform(post("/accounts/ACC-1")).andExpect(status().isMethodNotAllowed());
    mvc.perform(put("/accounts/ACC-1")).andExpect(status().isMethodNotAllowed());
    int collection = mvc.perform(post("/accounts")).andReturn().getResponse().getStatus();
    assertThat(collection).isIn(404, 405);
  }

  @Test
  @DisplayName("AC-12: edge - bare /accounts and trailing slash give a generic problem body")
  void ac12_edge_collectionAndTrailingSlash() throws Exception {
    for (String path : new String[] {"/accounts", "/accounts/", "/"}) {
      MvcResult result = mvc.perform(get(path)).andReturn();
      assertThat(result.getResponse().getStatus()).as(path).isEqualTo(404);
      assertThat(result.getResponse().getContentAsString())
          .as(path)
          .doesNotContain("org.springframework", "trace", "static resource");
    }
  }

  @Test
  @DisplayName("AC-8: edge - 400 body is generic Problem Details with no internals")
  void ac8_edge_400BodyHasNoInternals() throws Exception {
    MvcResult result = mvc.perform(get("/accounts/" + "a".repeat(65))).andReturn();
    assertThat(result.getResponse().getContentAsString())
        .doesNotContain("jakarta", "Pattern", "regexp", "HandlerMethod", "getAccount", "trace");
  }
}
