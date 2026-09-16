# Deployment checklist

1. Run `./scripts/compile.sh` and confirm the build finishes without warnings.
2. Choose an initial ceiling that matches the treasury you can actually fund.
3. Deploy, then read `ceiling()` and confirm it equals the constructor argument.
4. Allowlist the first borrowers with `setBorrowers`.
5. Confirm `available()` equals `ceiling()` before any draw happens.
6. Keep the owner key on a hardware wallet: it can move the cap and pause.
7. Watch `utilizationBps()` and raise the ceiling before it reaches 10000.
8. Pause with `setPaused(true)` if a borrower needs to be frozen quickly.
9. Lowering the ceiling below `totalDebt` reverts by design; collect
   repayments first if the cap has to shrink.
10. Record the deployment address and the ceiling in the release notes.
