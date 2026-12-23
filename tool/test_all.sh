#!/usr/bin/env bash
# Rust tests, Flutter analysis, then each integration test file on its own:
# flutter on Linux can't start the app a second time in one `flutter test` run.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
(cd "$root/core" && cargo test --quiet)
cd "$root/app"
flutter analyze
# The sync tests run against a local Nextcloud when RC_NEXTCLOUD_URL is set
# (RustyCoin's tool/nextcloud.sh start; eval "$(tool/nextcloud.sh env)"), and
# against a local RustyLocker when RL_TEST_URL is set
# (eval "$(../rustylocker/tool/test_server.sh start)").
defines=()
for v in RC_NEXTCLOUD_URL RC_NEXTCLOUD_USER RC_NEXTCLOUD_PASSWORD RL_TEST_URL RL_TEST_USER RL_TEST_PASSWORD; do
  if [[ -n "${!v:-}" ]]; then defines+=("--dart-define=$v=${!v}"); fi
done
for f in integration_test/*_test.dart; do
  echo "== $f"
  flutter test "$f" -d linux "${defines[@]}"
done
