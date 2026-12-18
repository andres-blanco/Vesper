#!/bin/bash
set -eu
cd "$(dirname "$0")"
dest="${1:-$PWD/build}"
mkdir -p "$dest"
stage="$(mktemp -d "$dest/.vesper.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/Vesper.app"
mkdir -p "$app/Contents/MacOS"
/usr/bin/python3 Tools/safety.py prepare "$app/Contents"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcrun swiftc -swift-version 5 ${FLAGS:--O} -target arm64-apple-macosx14.0 -module-cache-path "$dest/cache" Sources/*.swift -o "$app/Contents/MacOS/Vesper"
codesign --force --sign "${VESPER_SIGN_IDENTITY:--}" "$app"
/usr/bin/python3 Tools/safety.py binary "$app/Contents/MacOS/Vesper"

# Replace the generated bundle as a unit. Never merge in old resources.
target="$dest/Vesper.app"
if [[ -e "$target" || -L "$target" ]]; then
  if [[ -L "$target" || ! -f "$target/Contents/MacOS/Vesper" ]]; then
    echo "Refusing to replace an unexpected output at $target" >&2
    exit 1
  fi
  mv "$target" "$stage/previous.app"
fi
mv "$app" "$target"
echo "$target"
