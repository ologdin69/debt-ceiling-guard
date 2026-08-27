#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="$root/build"
mkdir -p "$out"

solc --optimize --bin --abi \
  --output-dir "$out" \
  "$root/contracts/DebtCeilingGuard.sol"

echo "artifacts written to $out"
