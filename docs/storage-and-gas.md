# Storage and gas notes

## Layout

| Slot | Variable | Notes |
| --- | --- | --- |
| 0 | `totalDebt` | first mutable slot, updated on every draw and repayment |
| 1 | `paused` | bool, occupies a full slot on its own |
| 2 | `_ceiling` | uint256, read by `available()` and `utilizationBps()` |
| 3 | `_debt` | mapping(address => uint256), one slot per borrower |
| 4 | `_allowed` | mapping(address => bool), packed per key |
| 5 | `_borrowers` | dynamic address array for enumeration |

The `owner` is immutable and lives in bytecode, so it never costs a
storage read.

## Gas profile

- `borrow` writes `_debt` and `totalDebt`: two warm storage updates plus
  the event, roughly 45k gas on a repeat draw.
- `repay` uses `unchecked` for the per-borrower subtraction because the
  amount is already bounded by the outstanding balance.
- `setBorrower` removal is swap-and-pop, so it costs one loop pass and a
  single `pop()` instead of shifting the array.
- `batchDebtOf` is a pure read loop and is safe to call from a front end
  with a few hundred addresses.

## Invariant

`totalDebt <= ceiling` holds after every external call. `setCeiling`
rejects values below `totalDebt`, and `borrow` compares the requested
amount against `available()` before touching storage.
