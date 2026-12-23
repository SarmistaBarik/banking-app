package com.banking.app.application;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountNotFoundException;
import com.banking.app.domain.AccountRepository;
import java.util.Optional;
import org.junit.jupiter.api.Test;

class AccountQueryServiceTest {

  private final AccountRepository repository = mock(AccountRepository.class);
  private final AccountQueryService service = new AccountQueryService(repository);
  private final AccountId id = new AccountId("ACC-1");

  @Test
  void shouldReturnAccount_whenPresent() {
    Account account = new Account(id);
    when(repository.findById(id)).thenReturn(Optional.of(account));
    assertThat(service.getAccount(id)).isEqualTo(account);
    verify(repository, never()).save(any());
    verify(repository, never()).update(any(), any());
  }

  @Test
  void shouldThrowNotFound_whenAbsent() {
    when(repository.findById(id)).thenReturn(Optional.empty());
    assertThatThrownBy(() -> service.getAccount(id))
        .isInstanceOfSatisfying(
            AccountNotFoundException.class, ex -> assertThat(ex.id()).isEqualTo(id));
    verify(repository, never()).save(any());
    verify(repository, never()).update(any(), any());
  }
}
