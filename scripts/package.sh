#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/build.sh
mkdir -p dist build
stage=$(mktemp -d "$PWD/build/package.XXXXXX")
mkdir "$stage/image"
ditto --norsrc --noextattr --noacl build/Build/Products/Release/QDir.app "$stage/image/QDir.app"
codesign --verify --deep "$stage/image/QDir.app"
architectures=$(lipo -archs "$stage/image/QDir.app/Contents/MacOS/QDir")
for target in arm64 x86_64; do
    case " $architectures " in
        *" $target "*) ;;
        *) echo "Missing $target in $architectures" >&2; exit 1 ;;
    esac
done
# Populate a clean filesystem so Finder metadata added by cloud-backed workspaces stays outside the image.
mkdir "$stage/mount"
hdiutil create -quiet -size 64m -fs HFS+ -volname QDir "$stage/writable.dmg"
hdiutil attach -quiet -nobrowse -mountpoint "$stage/mount" "$stage/writable.dmg"
trap 'hdiutil detach -quiet "$stage/mount"' EXIT
ditto --norsrc --noextattr --noacl "$stage/image/QDir.app" "$stage/mount/QDir.app"
codesign --verify --deep --strict "$stage/mount/QDir.app"
hdiutil detach -quiet "$stage/mount"
trap - EXIT
hdiutil convert "$stage/writable.dmg" -format UDZO -o "$stage/QDir.dmg"
hdiutil verify "$stage/QDir.dmg"
hdiutil attach -readonly -nobrowse -mountpoint "$stage/mount" "$stage/QDir.dmg"
trap 'hdiutil detach -quiet "$stage/mount"' EXIT
codesign --verify --deep --strict "$stage/mount/QDir.app"
cmp "$stage/mount/QDir.app/Contents/MacOS/QDir" "$stage/image/QDir.app/Contents/MacOS/QDir"
hdiutil detach -quiet "$stage/mount"
trap - EXIT
if [[ -e dist/QDir.app ]]; then mv dist/QDir.app "$stage/previous.app"; fi
mv "$stage/image/QDir.app" dist/QDir.app
mv "$stage/QDir.dmg" dist/QDir.dmg
# The mounted image passed strict verification. File Provider can add FinderInfo to a loose bundle.
codesign --verify --deep dist/QDir.app
(cd dist && shasum -a 256 QDir.dmg QDir.app/Contents/MacOS/QDir > SHA256SUMS.txt && shasum -a 256 -c SHA256SUMS.txt)
