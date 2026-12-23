package com.banking.app.application;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doCallRealMethod;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.spy;
import static org.mockito.Mockito.verify;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.AccountNotFoundException;
import com.banking.app.domain.AccountRepository;
import com.banking.app.domain.Deposit;
import com.banking.app.domain.DepositKey;
import com.banking.app.domain.DepositKeyConflictException;
import com.banking.app.domain.Money;
import com.banking.app.infrastructure.InMemoryAccountRepository;
import com.banking.app.infrastructure.InMemoryDepositRepository;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;

class DepositServiceTest {

  private final AccountId one = new AccountId("ACC-1");
  private final AccountId two = new AccountId("ACC-2");
  private final AccountRepository accounts =
      spy(
          new InMemoryAccountRepository(
              List.of(new Account(one, Money.of("100.00")), new Account(two, Money.of("250.50")))));
  private final DepositService service =
      new DepositService(accounts, new InMemoryDepositRepository());

  private static Deposit deposit(String key, AccountId id, String amount) {
    return new Deposit(new DepositKey(key), id, Money.of(amount));
  }

  private Money balance(AccountId id) {
    return accounts.findById(id).orElseThrow().balance();
  }

  @Test
  void shouldAddAmountAndReportNewBalance() {
    assertThat(service.deposit(deposit("A", one, "50.25")).newBalance())
        .isEqualTo(Money.of("150.25"));
    assertThat(balance(one)).isEqualTo(Money.of("150.25"));
    assertThat(balance(two)).isEqualTo(Money.of("250.50"));
    verify(accounts, never()).save(any());
  }

  @Test
  void shouldReturnOriginalConfirmation_whenRepeatedAfterAnotherDeposit() {
    service.deposit(deposit("A", one, "10"));
    service.deposit(deposit("B", one, "25"));

    assertThat(service.deposit(deposit("A", one, "10.00")).newBalance())
        .isEqualTo(Money.of("110.00"));
    assertThat(balance(one)).isEqualTo(Money.of("135.00"));
  }

  @Test
  void shouldRejectConflict_whenAmountDiffers() {
    service.deposit(deposit("A", one, "10"));

    assertThatThrownBy(() -> service.deposit(deposit("A", one, "20")))
        .isInstanceOf(DepositKeyConflictException.class)
        .hasMessage("The deposit key was already used.");
    assertThat(balance(one)).isEqualTo(Money.of("110.00"));
  }

  @Test
  void shouldRejectConflict_whenAccountDiffers() {
    service.deposit(deposit("A", one, "10"));

    assertThatThrownBy(() -> service.deposit(deposit("A", two, "10")))
        .isInstanceOf(DepositKeyConflictException.class);
    assertThat(balance(one)).isEqualTo(Money.of("110.00"));
    assertThat(balance(two)).isEqualTo(Money.of("250.50"));
  }

  @Test
  void shouldLeaveKeyFree_whenAccountUnknown() {
    AccountId unknown = new AccountId("NOPE");

    assertThatThrownBy(() -> service.deposit(deposit("A", unknown, "10")))
        .isInstanceOf(AccountNotFoundException.class);
    assertThat(accounts.findById(unknown)).isEmpty();
    assertThat(service.deposit(deposit("A", one, "10")).newBalance()).isEqualTo(Money.of("110.00"));
  }

  @Test
  void shouldLeaveKeyFree_whenUpdateFails() {
    doThrow(new IllegalStateException("boom")).when(accounts).update(any(), any());
    assertThatThrownBy(() -> service.deposit(deposit("A", one, "10")))
        .isInstanceOf(IllegalStateException.class);
    assertThat(balance(one)).isEqualTo(Money.of("100.00"));

    doCallRealMethod().when(accounts).update(any(), any());
    assertThat(service.deposit(deposit("A", one, "10")).newBalance()).isEqualTo(Money.of("110.00"));
    verify(accounts, never()).save(any());
  }

  @Test
  void shouldNotLoseUpdates_whenDifferentKeysAreConcurrent() throws Exception {
    List<Callable<Object>> calls = new ArrayList<>();
    for (int i = 0; i < 8; i++) {
      Deposit deposit = deposit("K-" + i, one, "10.00");
      calls.add(() -> service.deposit(deposit));
    }

    for (Future<Object> future : runTogether(calls)) {
      future.get();
    }

    assertThat(balance(one)).isEqualTo(Money.of("180.00"));
  }

  @Test
  void shouldAcceptExactlyOne_whenOneKeyIsSentForTwoAccountsAtOnce() throws Exception {
    List<Future<Object>> futures =
        runTogether(
            List.of(
                () -> service.deposit(deposit("A", one, "10")),
                () -> service.deposit(deposit("A", two, "10"))));

    int accepted = 0;
    for (Future<Object> future : futures) {
      try {
        future.get();
        accepted++;
      } catch (ExecutionException e) {
        assertThat(e.getCause()).isInstanceOf(DepositKeyConflictException.class);
      }
    }

    assertThat(accepted).isEqualTo(1);
    assertThat(balance(one).plus(balance(two))).isEqualTo(Money.of("360.50"));
  }

  private static List<Future<Object>> runTogether(List<Callable<Object>> calls)
      throws InterruptedException {
    ExecutorService pool = Executors.newFixedThreadPool(calls.size());
    CountDownLatch ready = new CountDownLatch(calls.size());
    try {
      List<Callable<Object>> gated = new ArrayList<>();
      for (Callable<Object> call : calls) {
        gated.add(
            () -> {
              ready.countDown();
              assertThat(ready.await(5, TimeUnit.SECONDS)).isTrue();
              return call.call();
            });
      }
      return pool.invokeAll(gated, 10, TimeUnit.SECONDS);
    } finally {
      pool.shutdownNow();
    }
  }
}
