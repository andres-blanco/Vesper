#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build
stage="$(mktemp -d build/.package.XXXXXX)"
trap 'rm -rf "$stage"' EXIT

archive=Vesper.zip
export VESPER_ONLINE_ONLY=0
if [[ "$#" == 1 && "$1" == --online ]]; then
  archive=Vesper-online.zip
  export VESPER_ONLINE_ONLY=1
elif [[ "$#" == 1 && "$1" == --source ]]; then
  revision="$(git rev-parse --verify HEAD)"
  # git archive would silently restore previews removed from the working copy.
  if ! git diff --quiet --no-renames --diff-filter=D "$revision" -- 'Assets/*.jpg'; then
    echo "HEAD still includes removed artwork. Commit the catalog changes before packaging source." >&2
    exit 1
  fi
  /usr/bin/python3 Tools/safety.py history "$revision"
  git archive --format=zip --prefix=Vesper/ -o "$stage/Vesper-source.zip" "$revision" -- . ':(exclude)ARTWORK-REVIEW.md'
  mv -f "$stage/Vesper-source.zip" build/Vesper-source.zip
  echo "$PWD/build/Vesper-source.zip"
  exit 0
elif [[ "$#" != 0 ]]; then
  echo "Usage: ./package.sh [--online | --source]" >&2
  exit 1
fi

# Always start with an empty bundle and archive, even on a repeated release.
FLAGS=-O ./build.sh "$stage" >/dev/null
codesign --verify --strict "$stage/Vesper.app"
(cd "$stage" && ZIPOPT= /usr/bin/zip -q -X -r Vesper.zip Vesper.app)
mv -f "$stage/Vesper.zip" build/$archive
echo "$PWD/build/$archive"
