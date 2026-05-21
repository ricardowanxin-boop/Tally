#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

cd "${REPO_ROOT}"

failures=0

check_absent() {
  local label="$1"
  local pattern="$2"
  shift 2

  if rg -n "${pattern}" "$@"; then
    echo "Release blocker: ${label}" >&2
    failures=$((failures + 1))
  fi
}

echo "== Tally release readiness =="
echo "Repo: ${REPO_ROOT}"
echo

echo "== Bundle identifier =="
check_absent "replace placeholder Bundle ID before TestFlight" \
  "PRODUCT_BUNDLE_IDENTIFIER = com\\.example\\.|fallbackBundleIdentifier = \"com\\.example\\." \
  Tally.xcodeproj/project.pbxproj Tally/Support/AppConfig.swift
echo

echo "== Public support and privacy links =="
check_absent "replace example.com support/docs/privacy URLs" \
  "https://example\\.com/" \
  Tally/Support/AppConfig.swift
echo

echo "== Support contact =="
if rg -n "static let supportEmail = \"\"" Tally/Support/AppConfig.swift; then
  echo "Release blocker: configure a real support email or a final TestFlight-only support policy." >&2
  failures=$((failures + 1))
fi
echo

if (( failures > 0 )); then
  echo "Release readiness failed with ${failures} blocker(s)." >&2
  exit 1
fi

echo "Release readiness passed."
