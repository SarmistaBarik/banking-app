package com.banking.app.application;

import com.banking.app.domain.AcceptedDeposit;
import com.banking.app.domain.Account;
import com.banking.app.domain.AccountNotFoundException;
import com.banking.app.domain.AccountRepository;
import com.banking.app.domain.Deposit;
import com.banking.app.domain.DepositKeyConflictException;
import com.banking.app.domain.DepositRepository;
import org.springframework.stereotype.Service;

/** Deposit use case: adds money once per key (BR-19 to BR-23). */
@Service
public class DepositService {

  private final AccountRepository accounts;
  private final DepositRepository deposits;

  public DepositService(AccountRepository accounts, DepositRepository deposits) {
    this.accounts = accounts;
    this.deposits = deposits;
  }

  public AcceptedDeposit deposit(Deposit deposit) {
    AcceptedDeposit accepted = deposits.recordOnce(deposit.key(), () -> apply(deposit));
    if (!accepted.deposit().equals(deposit)) {
      throw new DepositKeyConflictException();
    }
    return accepted;
  }

  private AcceptedDeposit apply(Deposit deposit) {
    Account updated =
        accounts
            .update(deposit.accountId(), account -> account.deposit(deposit.amount()))
            .orElseThrow(() -> new AccountNotFoundException(deposit.accountId()));
    return new AcceptedDeposit(deposit, updated.balance());
  }
}
