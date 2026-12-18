#!/bin/bash
set -eu
cd "$(dirname "$0")"
dir="$(mktemp -d "${TMPDIR:-/tmp}/Vesper.XXXXXX")"
export VESPER_TEST_DIR="$dir"
VESPER_ONLINE_ONLY=1 FLAGS="-Onone -DDEBUG" ./build.sh "$dir"
# Generate offline fixtures only inside the temporary test bundle.
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift -module-cache-path "$dir/cache" \
  Tools/TestPreviews.swift "$dir/Vesper.app/Contents/Resources"
codesign --force --sign - "$dir/Vesper.app"
VESPER_TEST_DIR="$dir/images" "$dir/Vesper.app/Contents/MacOS/Vesper" --smoke --image-test
VESPER_TEST_DIR="$dir/movements" "$dir/Vesper.app/Contents/MacOS/Vesper" --smoke --offline-test --movement-test
VESPER_TEST_DIR="$dir/sources" "$dir/Vesper.app/Contents/MacOS/Vesper" --smoke --source-test
VESPER_TEST_DIR="$dir/signin" "$dir/Vesper.app/Contents/MacOS/Vesper" --smoke --offline-test --keychain-test
VESPER_TEST_DIR="$dir/buildings" "$dir/Vesper.app/Contents/MacOS/Vesper" --smoke --offline-test --architecture-test
VESPER_TEST_DIR="$dir/sites" "$dir/Vesper.app/Contents/MacOS/Vesper" --smoke --offline-test --sites-test
VESPER_TEST_DIR="$dir/tours" "$dir/Vesper.app/Contents/MacOS/Vesper" --smoke --offline-test --tour-test
VESPER_TEST_DIR="$dir/mixed" "$dir/Vesper.app/Contents/MacOS/Vesper" --smoke --offline-test --mixed-onboarding
for mode in --prepare-draft --resume-draft; do
  VESPER_TEST_DIR="$dir/onboarding" "$dir/Vesper.app/Contents/MacOS/Vesper" --smoke --offline-test "$mode"
done
"$dir/Vesper.app/Contents/MacOS/Vesper" --smoke
"$dir/Vesper.app/Contents/MacOS/Vesper" --smoke --offline-test
online="$dir/online/Vesper.app"
mkdir -p "$online/Contents/MacOS"
VESPER_ONLINE_ONLY=1 /usr/bin/python3 Tools/safety.py prepare "$online/Contents"
cp "$dir/Vesper.app/Contents/MacOS/Vesper" "$online/Contents/MacOS/"
codesign --force --sign - "$online"
VESPER_TEST_DIR="$dir/downloads" "$online/Contents/MacOS/Vesper" --smoke --online-test
echo "Test library and screenshots in $dir"
