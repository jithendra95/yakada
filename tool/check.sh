#!/bin/bash
# Checks the format, runs the analyzer, and runs every unit, repository, and widget test.
# Two parallel test groups keep an 8 GB machine responsive.
#   --fast      skips the tests
#   --coverage  also writes coverage/core.info and coverage/ui.info
cd "$(dirname "$0")/.." || exit 1
fast='' coverage=''
for option in "$@"; do
  case "$option" in
    --fast) fast=1 ;;
    --coverage) coverage=1 ;;
    *) echo "Unknown option: $option" >&2; exit 2 ;;
  esac
done
logs=$(mktemp -d)
flutter pub get >"$logs/pub" 2>&1 || { cat "$logs/pub"; exit 1; }

find lib test integration_test test_driver tool -name '*.dart' ! -name '*.g.dart' -print0 |
  xargs -0 dart format --output=none --set-exit-if-changed >"$logs/format" 2>&1 & format=$!
# `flutter analyze` can stop after a partial pass while tests start, and miss findings.
dart analyze --fatal-infos >"$logs/analyze" 2>&1 & analyze=$!
if [ -z "$fast" ]; then
  # Only one group builds assets. Two would write the same files on a fresh checkout.
  flutter test --no-test-assets --concurrency=3 ${coverage:+--coverage --coverage-path=coverage/core.info} \
    test/architecture_test.dart test/domain test/data test/services >"$logs/core" 2>&1 & core=$!
  flutter test --concurrency=3 ${coverage:+--coverage --coverage-path=coverage/ui.info} \
    test/app test/shared test/features >"$logs/ui" 2>&1 & ui=$!
fi

status=0
report() {
  if wait "$2"; then echo "PASS $1: $(tr '\r' '\n' <"$logs/$1" | grep -v '^ *$' | tail -1)"
  else status=1; echo "FAIL $1 (full log: $logs/$1)"; tr '\r' '\n' <"$logs/$1" | grep -E '^Changed|\[E\]|Error|(error|warning|info) - |Expected|Actual' | head -40; fi
}
report format $format; report analyze $analyze
if [ -z "$fast" ]; then report core "$core"; report ui "$ui"; fi
exit $status
