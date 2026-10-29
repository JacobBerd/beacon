#!/usr/bin/env bash
# Run the Beacon test suite N times (default 20). Exit 1 on first failure.
set -euo pipefail
cd "$(dirname "$0")"
RUNS="${1:-20}"

for i in $(seq 1 "$RUNS"); do
  echo "=== repeat run $i / $RUNS ==="
  alr --non-interactive run
done

echo "All $RUNS runs passed."
