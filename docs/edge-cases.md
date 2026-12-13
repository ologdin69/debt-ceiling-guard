# Revert reference

| Error | Trigger | Recovery |
| --- | --- | --- |
| `ZeroAmount` | `borrow` or `repay` called with 0 | pass a non-zero amount |
| `NotBorrower` | caller is not allowlisted | owner calls `setBorrower` |
| `CeilingExceeded` | draw larger than `available()` | repay debt or raise the ceiling |
| `RepayTooLarge` | repayment above caller debt | repay at most `debtOf(caller)` |
| `CeilingTooLow` | new ceiling below `totalDebt` | collect repayments first |
| `InvalidCeiling` | ceiling set to 0 | pass a positive value |
| `GuardPaused` | borrow or repay while paused | owner calls `setPaused(false)` |
| `NoChange` | allowlist or pause set to its current value | none needed |
| `Unauthorized` | non-owner calls an admin function | call from the owner key |
| `ZeroAddress` | allowlisting `address(0)` | pass a real address |

Use `previewBorrow(account, amount)` to check a draw off-chain before
submitting it; it mirrors the same guards without writing storage.
