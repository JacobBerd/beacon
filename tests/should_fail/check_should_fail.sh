#!/usr/bin/env bash
# Compile each should_fail case; require failure + every expected needle.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE/.."

failed=0
while IFS='|' read -r -a fields; do
  adb="${fields[0]:-}"
  [[ -z "$adb" || "$adb" =~ ^# ]] && continue
  base="${adb%.adb}"
  echo "Checking $adb ..."
  set +e
  out=$(alr --non-interactive exec -- gprbuild -q \
    -P should_fail/should_fail.gpr -XSF_MAIN="$base" 2>&1)
  status=$?
  set -e
  if [[ $status -eq 0 ]]; then
    echo "FAIL: $adb compiled successfully (should not)"
    failed=$((failed + 1))
    continue
  fi
  missing=0
  for needle in "${fields[@]:1}"; do
    needle="${needle%$'\r'}"
    if ! grep -Fq -- "$needle" <<<"$out"; then
      echo "FAIL: $adb missing expected text '$needle'"
      missing=1
    fi
  done
  if [[ $missing -ne 0 ]]; then
    echo "$out"
    failed=$((failed + 1))
    continue
  fi
  echo "PASS: $adb"
done < "$HERE/expected_errors.txt"

if [[ $failed -ne 0 ]]; then
  echo "$failed case(s) failed"
  exit 1
fi
echo "All should_fail cases passed."
