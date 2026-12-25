#!/usr/bin/env bash
set -euo pipefail

bench_bundle_id="dev.satanshumishra.fieldNotesBench"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
built="$root/build/macos/Build/Products/Profile/Field Notes.app"
bench="$root/build/bench/macos/Field Notes Bench.app"

cd "$root"
FLUTTER_XCODE_PRODUCT_BUNDLE_IDENTIFIER="$bench_bundle_id" \
  flutter build macos --profile --target lib/main_bench.dart </dev/null

identifier="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$built/Contents/Info.plist")"
if [[ "$identifier" != "$bench_bundle_id" ]]; then
  echo "The bench was built as $identifier, not $bench_bundle_id." >&2
  exit 1
fi

rm -rf "$bench"
mkdir -p "$(dirname "$bench")"
ditto "$built" "$bench"
echo "$bench"
