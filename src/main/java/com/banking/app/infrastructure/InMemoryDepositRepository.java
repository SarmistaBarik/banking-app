package com.banking.app.infrastructure;

import com.banking.app.domain.AcceptedDeposit;
import com.banking.app.domain.DepositKey;
import com.banking.app.domain.DepositRepository;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import java.util.function.Supplier;
import org.springframework.stereotype.Repository;

/** In-memory, thread-safe key store (ADR-0005, ADR-0013). Keys are never evicted (BR-23). */
@Repository
public class InMemoryDepositRepository implements DepositRepository {

  // Keyed by String because it is Comparable, which keeps lookups fast for colliding hashes.
  private final ConcurrentMap<String, AcceptedDeposit> deposits = new ConcurrentHashMap<>();

  @Override
  public AcceptedDeposit recordOnce(DepositKey key, Supplier<AcceptedDeposit> operation) {
    return deposits.computeIfAbsent(
        key.value(),
        value -> {
          AcceptedDeposit result = operation.get();
          if (result == null) {
            throw new IllegalStateException("The operation must return a result");
          }
          return result;
        });
  }
}
