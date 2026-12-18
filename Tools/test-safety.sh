#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/Tools"
cp -R .gitignore .githooks LICENSE THIRD-PARTY.md package.sh "$tmp/"
cp Tools/safety.py "$tmp/Tools/"
cd "$tmp"
git init -q -b main
git config user.email test@example.invalid
git config user.name Test
git config commit.gpgSign false
git config core.hooksPath .githooks
git add .
git commit -qm baseline

# Confirm the hooks reject artwork even if it is force-added.
mkdir Assets
echo image > Assets/removed.jpg
echo inventory > ARTWORK-REVIEW.md
git check-ignore -q ARTWORK-REVIEW.md
git add -f Assets/removed.jpg
if git commit -qm artwork 2>error; then exit 1; fi
grep -q 'ignored file' error
git restore --staged Assets/removed.jpg
./package.sh --source
if unzip -Z1 build/Vesper-source.zip | grep -Eq 'removed.jpg|ARTWORK-REVIEW.md'; then exit 1; fi

# A forced addition must be caught even with no recognizable token inside.
echo private > .env.local
git check-ignore -q .env.local
git add -f .env.local
if git commit -qm forced 2>error; then exit 1; fi
grep -q 'ignored file' error
git restore --staged .env.local

# Scan the index, not the newer working copy. Check all outgoing history.
sample="sk-proj-$(printf '%032d' 1)"
echo "$sample" > example.txt
git add example.txt
echo clean > example.txt
if git commit -qm unsafe 2>error; then exit 1; fi
grep -q 'Possible credential' error
if grep -q "$sample" error; then exit 1; fi
git -c core.hooksPath=/dev/null commit -qm fixture
git add example.txt
git commit -qm clean
if echo "refs/heads/main $(git rev-parse HEAD) refs/heads/main 0000" | .githooks/pre-push 2>error; then exit 1; fi
grep -q 'Possible credential' error

mkdir Sources Contents LocalSources
echo "$sample" > LocalSources/private.json
git check-ignore -q LocalSources/private.json
echo info > Info.plist
for f in Vesper.icns places.json affinity.json index.json locations.json mexico.json more.json movements.json museums.json pan-klub.json traits.json; do
  echo data > "Assets/$f"
done
echo '[[0,0,0,0,0,0,0,0,0,0,0,"preview"]]' > Assets/feature.json
echo image > Assets/preview.jpg
echo '{"buildings":[{"views":[{"page":7,"bundled":true},{"page":8}]}]}' > Assets/architecture.json
echo image > Assets/photo-7.jpg
echo "$sample" > Assets/photo-8.jpg
echo "$sample" > Assets/auth.json
echo "$sample" > Assets/unlisted.jpg
/usr/bin/python3 Tools/safety.py prepare Contents
test -f Contents/Resources/preview.jpg
test -f Contents/Resources/photo-7.jpg
test ! -e Contents/Resources/photo-8.jpg
test -f Contents/Resources/architecture.json
test -f Contents/Resources/movements.json
test -f Contents/Resources/mexico.json
test ! -e Contents/Resources/pan-klub.json
test ! -e Contents/Resources/private.json
test ! -e Contents/Resources/auth.json
test ! -e Contents/Resources/unlisted.jpg
mkdir Online
VESPER_ONLINE_ONLY=1 /usr/bin/python3 Tools/safety.py prepare Online
test -f Online/Resources/feature.json
for notice in LICENSE THIRD-PARTY.md; do
  cmp "$notice" "Contents/Resources/$notice"
  cmp "$notice" "Online/Resources/$notice"
  unzip -p build/Vesper-source.zip "Vesper/$notice" | cmp "$notice" -
done
test ! -e Online/Resources/pan-klub.json
test ! -e Online/Resources/private.json
test ! -e Online/Resources/preview.jpg
test ! -e Online/Resources/photo-7.jpg
mkdir Linked
ln -sf auth.json Assets/preview.jpg
if /usr/bin/python3 Tools/safety.py prepare Linked 2>error; then exit 1; fi
grep -q 'regular file' error
echo "Git and packaging checks passed"
