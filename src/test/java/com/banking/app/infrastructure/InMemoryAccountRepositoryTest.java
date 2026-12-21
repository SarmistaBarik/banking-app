package com.banking.app.infrastructure;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import com.banking.app.domain.Money;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import org.junit.jupiter.api.Test;

class InMemoryAccountRepositoryTest {

  private static final AccountId ACC = new AccountId("ACC-1");

  private final InMemoryAccountRepository repository = new InMemoryAccountRepository(List.of());

  private static Account account(String balance) {
    return new Account(ACC, Money.of(balance));
  }

  @Test
  void shouldBeEmpty_whenCreatedWithNoAccounts() {
    assertThat(repository.findById(ACC)).isEmpty();
  }

  @Test
  void shouldStoreGivenAccounts_whenCreatedWithCollection() {
    InMemoryAccountRepository seeded = new InMemoryAccountRepository(List.of(account("5.00")));
    assertThat(seeded.findById(ACC)).contains(account("5.00"));
  }

  @Test
  void shouldRejectDuplicateIds_whenCreatedWithCollection() {
    List<Account> duplicates = List.of(account("1.00"), account("2.00"));
    assertThatThrownBy(() -> new InMemoryAccountRepository(duplicates))
        .isInstanceOf(IllegalArgumentException.class);
  }

  @Test
  void shouldFindAccount_whenSaved() {
    Account account = new Account(ACC);
    assertThat(repository.save(account)).isEqualTo(account);
    assertThat(repository.findById(account.id())).contains(account);
  }

  @Test
  void shouldNotFind_whenCaseDiffers() {
    repository.save(new Account(ACC));
    assertThat(repository.findById(new AccountId("acc-1"))).isEmpty();
  }

  @Test
  void shouldStoreAndReturnResult_whenUpdatingExisting() {
    repository.save(account("1.00"));
    assertThat(repository.update(ACC, a -> a.withBalance(Money.of("7.00"))))
        .contains(account("7.00"));
    assertThat(repository.findById(ACC)).contains(account("7.00"));
  }

  @Test
  void shouldReturnEmptyWithoutCalling_whenUpdatingAbsent() {
    AtomicBoolean called = new AtomicBoolean();
    assertThat(
            repository.update(
                ACC,
                a -> {
                  called.set(true);
                  return a;
                }))
        .isEmpty();
    assertThat(called).isFalse();
    assertThat(repository.findById(ACC)).isEmpty();
  }

  @Test
  void shouldKeepAccountAndPropagate_whenChangeThrows() {
    repository.save(account("1.00"));
    assertThatThrownBy(
            () ->
                repository.update(
                    ACC,
                    a -> {
                      throw new IllegalArgumentException("boom");
                    }))
        .isInstanceOf(IllegalArgumentException.class);
    assertThat(repository.findById(ACC)).contains(account("1.00"));
  }

  @Test
  void shouldKeepAccount_whenChangeReturnsNull() {
    repository.save(account("1.00"));
    assertThatThrownBy(() -> repository.update(ACC, a -> null))
        .isInstanceOf(IllegalStateException.class);
    assertThat(repository.findById(ACC)).contains(account("1.00"));
  }

  @Test
  void shouldKeepAccount_whenChangeReturnsOtherId() {
    repository.save(account("1.00"));
    assertThatThrownBy(
            () -> repository.update(ACC, a -> new Account(new AccountId("OTHER"), a.balance())))
        .isInstanceOf(IllegalStateException.class);
    assertThat(repository.findById(ACC)).contains(account("1.00"));
    assertThat(repository.findById(new AccountId("OTHER"))).isEmpty();
  }

  @Test
  void shouldLoseNoUpdate_whenUpdatedConcurrently() throws Exception {
    repository.save(account("0.00"));
    int threads = 8;
    int perThread = 500;
    ExecutorService pool = Executors.newFixedThreadPool(threads);
    CountDownLatch start = new CountDownLatch(1);
    List<Future<?>> futures = new ArrayList<>();
    for (int t = 0; t < threads; t++) {
      futures.add(
          pool.submit(
              () -> {
                start.await();
                for (int i = 0; i < perThread; i++) {
                  repository.update(ACC, a -> a.withBalance(a.balance().plus(Money.of("0.01"))));
                }
                return null;
              }));
    }
    start.countDown();
    for (Future<?> f : futures) {
      f.get(30, TimeUnit.SECONDS);
    }
    pool.shutdown();
    assertThat(repository.findById(ACC)).contains(account("40.00"));
  }

  @Test
  void shouldNeverSeeTornBalance_whenReadingDuringUpdates() throws Exception {
    repository.save(account("0.00"));
    int writers = 4;
    int perWriter = 500;
    ExecutorService pool = Executors.newFixedThreadPool(writers + 2);
    CountDownLatch start = new CountDownLatch(1);
    AtomicBoolean done = new AtomicBoolean();
    List<Future<?>> writerFutures = new ArrayList<>();
    for (int t = 0; t < writers; t++) {
      writerFutures.add(
          pool.submit(
              () -> {
                start.await();
                for (int i = 0; i < perWriter; i++) {
                  repository.update(ACC, a -> a.withBalance(a.balance().plus(Money.of("0.01"))));
                }
                return null;
              }));
    }
    List<Future<?>> readerFutures = new ArrayList<>();
    for (int r = 0; r < 2; r++) {
      readerFutures.add(
          pool.submit(
              () -> {
                start.await();
                BigDecimal max = new BigDecimal("20.00");
                while (!done.get()) {
                  BigDecimal seen = repository.findById(ACC).orElseThrow().balance().amount();
                  assertThat(seen).isBetween(BigDecimal.ZERO, max);
                  assertThat(seen.scale()).isEqualTo(2);
                }
                return null;
              }));
    }
    start.countDown();
    for (Future<?> f : writerFutures) {
      f.get(30, TimeUnit.SECONDS);
    }
    done.set(true);
    for (Future<?> f : readerFutures) {
      f.get(30, TimeUnit.SECONDS);
    }
    pool.shutdown();
    assertThat(repository.findById(ACC)).contains(account("20.00"));
  }

  @Test
  void shouldStoreAll_whenSavedConcurrently() throws Exception {
    int threads = 8;
    int perThread = 500;
    ExecutorService pool = Executors.newFixedThreadPool(threads);
    CountDownLatch start = new CountDownLatch(1);
    List<Future<?>> futures = new ArrayList<>();
    for (int t = 0; t < threads; t++) {
      int offset = t;
      futures.add(
          pool.submit(
              () -> {
                start.await();
                for (int i = 0; i < perThread; i++) {
                  AccountId id = new AccountId("T" + offset + "-" + i);
                  repository.save(new Account(id));
                  assertThat(repository.findById(id)).isPresent();
                }
                return null;
              }));
    }
    start.countDown();
    for (Future<?> f : futures) {
      f.get(30, TimeUnit.SECONDS);
    }
    pool.shutdown();
    for (int t = 0; t < threads; t++) {
      for (int i = 0; i < perThread; i++) {
        assertThat(repository.findById(new AccountId("T" + t + "-" + i))).isPresent();
      }
    }
  }
}
