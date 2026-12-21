package com.banking.app.infrastructure;

import static org.assertj.core.api.Assertions.assertThat;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.Money;
import org.junit.jupiter.api.Test;

class SampleAccountsTest {

  @Test
  void shouldListExactlyTheThreeSampleAccounts() {
    assertThat(SampleAccounts.all())
        .containsExactly(
            new Account(new AccountId("ACC-0"), Money.of("0.00")),
            new Account(new AccountId("ACC-1"), Money.of("100.00")),
            new Account(new AccountId("ACC-2"), Money.of("250.50")));
  }

  @Test
  void shouldSeedSamplesOnly_whenCreatedWithDefaultConstructor() {
    InMemoryAccountRepository repository = new InMemoryAccountRepository();
    assertThat(repository.findById(new AccountId("ACC-0")))
        .contains(new Account(new AccountId("ACC-0"), Money.of("0.00")));
    assertThat(repository.findById(new AccountId("ACC-1")))
        .contains(new Account(new AccountId("ACC-1"), Money.of("100.00")));
    assertThat(repository.findById(new AccountId("ACC-2")))
        .contains(new Account(new AccountId("ACC-2"), Money.of("250.50")));
    assertThat(repository.findById(new AccountId("NOPE"))).isEmpty();
    assertThat(repository.findById(new AccountId("acc-1"))).isEmpty();
  }
}
