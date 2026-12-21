#!/usr/bin/env bash
# Rust tests, Flutter analysis, then each integration test file on its own:
# flutter on Linux can't start the app a second time in one `flutter test` run.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
(cd "$root/core" && cargo test --quiet)
cd "$root/app"
flutter analyze
for f in integration_test/*_test.dart; do
  echo "== $f"
  flutter test "$f" -d linux
done
