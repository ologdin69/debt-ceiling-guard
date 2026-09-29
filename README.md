# debt-ceiling-guard

One global debt ceiling shared by every borrower. The contract keeps a
per-address ledger in a mapping, refuses any draw that would push total
debt past `ceiling()`, and lets the owner move the cap only when existing
debt still fits underneath it.

## Quick start

```sh
solc --bin --abi contracts/DebtCeilingGuard.sol
```

The tail of the output looks like this:

```
======= contracts/DebtCeilingGuard.sol:DebtCeilingGuard =======
Binary:
608060405234801561001057600080fd5b503360...
Contract JSON ABI
[{"inputs":[{"internalType":"uint256","name":"initialCeiling",...
```

## How it works

- The owner deploys with a non-zero ceiling; `ceiling()` returns it.
- `setBorrower(account, true)` allowlists an address before it can draw.
- `borrow(amount)` checks `totalDebt + amount <= _ceiling` and reverts
  with `CeilingExceeded(requested, available)` when the guard would break.
- `repay(amount)` lowers the caller's debt and the global total.
- `setCeiling(newCeiling)` rejects values below `totalDebt`, so the
  invariant `totalDebt <= ceiling` holds after every call.

## Contract API

| Function | Access | Purpose |
| --- | --- | --- |
| `borrow(uint256)` | borrower | Draw debt under the ceiling |
| `repay(uint256)` | borrower | Return outstanding debt |
| `ceiling()` | anyone | Current global ceiling |
| `available()` | anyone | Headroom left before the cap |
| `debtOf(address)` | anyone | Outstanding debt per borrower |
| `utilizationBps()` | anyone | Debt in basis points of the ceiling |
| `previewBorrow(address,uint256)` | anyone | Dry-run a draw |
| `setCeiling(uint256)` | owner | Move the global cap |
| `setBorrower(address,bool)` | owner | Allowlist or remove one address |
| `setBorrowers(address[],bool)` | owner | Batch allowlist |
| `setPaused(bool)` | owner | Halt or resume activity |

## Example

```solidity
DebtCeilingGuard guard = new DebtCeilingGuard(1_000_000e18);
guard.setBorrower(alice, true);
guard.borrow(250_000e18);   // totalDebt == 250_000e18
guard.available();          // 750_000e18
guard.utilizationBps();     // 2500
```

## Development

```sh
./scripts/compile.sh
```

The script runs `solc --optimize --bin --abi` and writes artifacts to
`build/`. There is no framework, no package manager and no external
import, so the contract compiles on its own.

## Layout

```
contracts/DebtCeilingGuard.sol   contract, interface and library
scripts/compile.sh               standalone solc build
docs/storage-and-gas.md          storage map and gas notes
deploy/checklist.md              pre-deploy checks
```

## Limitations and license

Debt is unsecured: repayment is pushed by the borrower, there is no
liquidation path and no interest accrual. Released under the MIT license,
see `LICENSE`.
