package com.banking.app.infrastructure;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.banking.app.domain.AcceptedDeposit;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.Deposit;
import com.banking.app.domain.DepositKey;
import com.banking.app.domain.Money;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;

class InMemoryDepositRepositoryTest {

  private final InMemoryDepositRepository repository = new InMemoryDepositRepository();
  private final DepositKey key = new DepositKey("KEY-A");

  private AcceptedDeposit result(String amount) {
    return new AcceptedDeposit(
        new Deposit(key, new AccountId("ACC-1"), Money.of(amount)), Money.of(amount));
  }

  @Test
  void shouldReturnRecordedResultWithoutRunningAgain() {
    AcceptedDeposit first = repository.recordOnce(key, () -> result("10"));
    AtomicInteger runs = new AtomicInteger();
    AcceptedDeposit second =
        repository.recordOnce(
            key,
            () -> {
              runs.incrementAndGet();
              return result("20");
            });
    assertThat(second).isEqualTo(first);
    assertThat(runs).hasValue(0);
  }

  @Test
  void shouldTreatKeysAsCaseSensitive() {
    repository.recordOnce(key, () -> result("10"));
    assertThat(repository.recordOnce(new DepositKey("key-a"), () -> result("20")))
        .isEqualTo(result("20"));
  }

  @Test
  void shouldRecordNothing_whenOperationThrows() {
    assertThatThrownBy(
            () ->
                repository.recordOnce(
                    key,
                    () -> {
                      throw new IllegalStateException("boom");
                    }))
        .isInstanceOf(IllegalStateException.class)
        .hasMessage("boom");
    assertThat(repository.recordOnce(key, () -> result("10"))).isEqualTo(result("10"));
  }

  @Test
  void shouldThrowAndRecordNothing_whenOperationReturnsNull() {
    assertThatThrownBy(() -> repository.recordOnce(key, () -> null))
        .isInstanceOf(IllegalStateException.class);
    assertThat(repository.recordOnce(key, () -> result("10"))).isEqualTo(result("10"));
  }

  @Test
  void shouldMakeSecondCallerWait_whenSameKeyIsInProgress() throws Exception {
    CountDownLatch entered = new CountDownLatch(1);
    CountDownLatch release = new CountDownLatch(1);
    AtomicInteger secondRuns = new AtomicInteger();
    ExecutorService pool = Executors.newFixedThreadPool(2);
    try {
      Future<AcceptedDeposit> first =
          pool.submit(
              () ->
                  repository.recordOnce(
                      key,
                      () -> {
                        entered.countDown();
                        await(release);
                        return result("10");
                      }));
      await(entered);
      Future<AcceptedDeposit> second =
          pool.submit(
              () ->
                  repository.recordOnce(
                      key,
                      () -> {
                        secondRuns.incrementAndGet();
                        return result("20");
                      }));

      assertThatThrownBy(() -> second.get(200, TimeUnit.MILLISECONDS))
          .isInstanceOf(TimeoutException.class);
      release.countDown();

      assertThat(first.get(5, TimeUnit.SECONDS)).isEqualTo(result("10"));
      assertThat(second.get(5, TimeUnit.SECONDS)).isEqualTo(result("10"));
      assertThat(secondRuns).hasValue(0);
    } finally {
      release.countDown();
      pool.shutdownNow();
    }
  }

  private static void await(CountDownLatch latch) {
    try {
      assertThat(latch.await(5, TimeUnit.SECONDS)).isTrue();
    } catch (InterruptedException e) {
      Thread.currentThread().interrupt();
      throw new IllegalStateException(e);
    }
  }
}
