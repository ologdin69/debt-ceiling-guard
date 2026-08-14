# debt-ceiling-guard

A debt ledger with one hard global ceiling. Borrowers draw with
`borrow(amount)`; the contract refuses any draw that would push total
debt past `ceiling()`.

```sh
solc --bin --abi contracts/DebtCeilingGuard.sol
```

Work in progress: admin controls and repayment land next.
