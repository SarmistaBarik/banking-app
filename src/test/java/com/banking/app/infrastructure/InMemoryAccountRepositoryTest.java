package com.banking.app.infrastructure;

import static org.assertj.core.api.Assertions.assertThat;

import com.banking.app.domain.Account;
import com.banking.app.domain.AccountId;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;

class InMemoryAccountRepositoryTest {

  private final InMemoryAccountRepository repository = new InMemoryAccountRepository();

  @Test
  void shouldBeEmpty_whenCreated() {
    assertThat(repository.findById(new AccountId("ACC-1"))).isEmpty();
  }

  @Test
  void shouldFindAccount_whenSaved() {
    Account account = new Account(new AccountId("ACC-1"));
    assertThat(repository.save(account)).isEqualTo(account);
    assertThat(repository.findById(account.id())).contains(account);
  }

  @Test
  void shouldNotFind_whenCaseDiffers() {
    repository.save(new Account(new AccountId("ACC-1")));
    assertThat(repository.findById(new AccountId("acc-1"))).isEmpty();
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
