#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SIMULATOR_NAME="${TALLY_SIMULATOR_NAME:-iPhone 17}"

cd "${REPO_ROOT}"

echo "== Tally preflight =="
echo "Repo: ${REPO_ROOT}"
echo "Simulator: ${SIMULATOR_NAME}"
echo

echo "== Guard: no tester-facing template text =="
if rg -n "hello@example\\.com|当前模板" README.md Tally; then
  echo "Found tester-facing template text. Please remove it before handoff." >&2
  exit 1
fi
echo "Template text guard passed."
echo

echo "== Build: iOS Simulator =="
xcodebuild -project Tally.xcodeproj \
  -scheme Tally \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
echo

echo "== UI tests: ${SIMULATOR_NAME} =="
xcodebuild test -project Tally.xcodeproj \
  -scheme Tally \
  -destination "platform=iOS Simulator,name=${SIMULATOR_NAME}" \
  CODE_SIGNING_ALLOWED=NO
echo

echo "== Build: generic iOS device =="
xcodebuild -project Tally.xcodeproj \
  -scheme Tally \
  -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO \
  build
echo

echo "Preflight passed."
