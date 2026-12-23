package com.banking.app.acceptance;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountRepository;
import com.banking.app.domain.Money;
import java.net.URI;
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
class AccountLookupAcceptanceTest {

  private static final String LONG_ID = "a1-".repeat(21) + "Z"; // 64 chars

  @Autowired private MockMvc mvc;
  @Autowired private AccountRepository repository;

  @BeforeEach
  void seed() {
    repository.save(new Account(new AccountId(LONG_ID)));
    repository.save(new Account(new AccountId("7")));
  }

  @Test
  @DisplayName("AC-4: existing account returns its identifier and nothing else")
  void ac4_existingAccountReturned() throws Exception {
    mvc.perform(get("/accounts/ACC-1"))
        .andExpect(status().isOk())
        .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
        .andExpect(content().json("{\"id\":\"ACC-1\"}", true));
  }

  @Test
  @DisplayName("AC-5: lookup returns no balance, amount or currency")
  void ac5_noMonetaryInformation() throws Exception {
    MvcResult result =
        mvc.perform(get("/accounts/ACC-1"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.length()").value(1))
            .andReturn();
    assertThat(result.getResponse().getContentAsString().toLowerCase())
        .doesNotContain("balance", "amount", "currency");
  }

  @Test
  @DisplayName("AC-6: repeated lookups give identical answers and leave the account unchanged")
  void ac6_lookupChangesNothing() throws Exception {
    String first =
        mvc.perform(get("/accounts/ACC-1")).andReturn().getResponse().getContentAsString();
    for (int i = 0; i < 5; i++) {
      String again =
          mvc.perform(get("/accounts/ACC-1")).andReturn().getResponse().getContentAsString();
      assertThat(again).isEqualTo(first);
    }
    assertThat(repository.findById(new AccountId("ACC-1")))
        .contains(new Account(new AccountId("ACC-1"), Money.of("100.00")));
  }

  @Test
  @DisplayName("AC-7: unknown account is reported as not found with a generic message")
  void ac7_unknownAccountNotFound() throws Exception {
    MvcResult result =
        mvc.perform(get("/accounts/NOPE"))
            .andExpect(status().isNotFound())
            .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
            .andExpect(jsonPath("$.detail").value("The account was not found."))
            .andReturn();
    assertThat(result.getResponse().getContentAsString())
        .doesNotContain("trace", "exception", "com.banking", "AccountNotFound");
  }

  @Test
  @DisplayName("AC-8: 65-character identifier is rejected as invalid, not as not found")
  void ac8_tooLongRejected() throws Exception {
    mvc.perform(get("/accounts/" + "a".repeat(65)))
        .andExpect(status().isBadRequest())
        .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
        .andExpect(jsonPath("$.detail").value(org.hamcrest.Matchers.containsString("invalid")));
  }

  @Test
  @DisplayName("AC-9: identifier with a disallowed character is rejected as invalid")
  void ac9_disallowedCharacterRejected() throws Exception {
    for (String bad :
        new String[] {"AC_1", "AC.1", "AC%201", "AC%C3%A91", "AC*1", "AC%5F1", "AC%2F1"}) {
      MvcResult result = mvc.perform(get(URI.create("/accounts/" + bad))).andReturn();
      // MockMvc: Spring decodes AC%2F1 to AC/1, which fails @Pattern. Over real HTTP, Tomcat
      // rejects an encoded slash itself, also with 400.
      assertThat(result.getResponse().getStatus()).as(bad).isEqualTo(400);
      assertThat(result.getResponse().getContentAsString())
          .as(bad)
          .doesNotContain("com.banking", "Exception", "trace");
    }
  }

  @Test
  @DisplayName("AC-9: edge - 64 chars with underscore at the end is still invalid")
  void ac9_edge_boundaryWithBadChar() throws Exception {
    mvc.perform(get("/accounts/" + "a".repeat(63) + "_")).andExpect(status().isBadRequest());
  }

  @Test
  @DisplayName("AC-10: identifier of exactly 64 characters is accepted")
  void ac10_maxLengthAccepted() throws Exception {
    assertThat(LONG_ID).hasSize(64);
    mvc.perform(get("/accounts/" + LONG_ID))
        .andExpect(status().isOk())
        .andExpect(content().json("{\"id\":\"" + LONG_ID + "\"}", true));
  }

  @Test
  @DisplayName("AC-11: single-character identifier is accepted")
  void ac11_singleCharAccepted() throws Exception {
    mvc.perform(get("/accounts/7"))
        .andExpect(status().isOk())
        .andExpect(content().json("{\"id\":\"7\"}", true));
  }

  @Test
  @DisplayName("AC-14: identifiers differing only in case are different accounts")
  void ac14_caseSensitive() throws Exception {
    MvcResult result =
        mvc.perform(get("/accounts/acc-1")).andExpect(status().isNotFound()).andReturn();
    assertThat(result.getResponse().getContentAsString()).doesNotContain("ACC-1");
  }
}
