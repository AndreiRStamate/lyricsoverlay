#!/bin/bash
# Build a universal app without installing or launching it.
set -euo pipefail
cd "$(dirname "$0")"
[[ "$(uname -s)" == Darwin ]] || { echo "Run on macOS with Xcode tools." >&2; exit 1; }
plutil -lint Info.plist
version=$(plutil -extract CFBundleShortVersionString raw -o - Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
work=$(mktemp -d "${TMPDIR:-/tmp}/lyrics.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/Lyrics Native.app"
bin="$app/Contents/MacOS/Lyrics"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" dist
cp Info.plist "$app/Contents/"
cp LICENSE "$app/Contents/Resources/"
for arch in arm64 x86_64; do
    xcrun swiftc -swift-version 5 -O -target "$arch-apple-macosx13.0" -module-name Lyrics Lyrics.swift -o "$work/Lyrics-$arch"
done
xcrun lipo -create "$work/Lyrics-arm64" "$work/Lyrics-x86_64" -output "$bin"
chmod 755 "$bin"
xcrun swift Icon.swift "$work/Lyrics.iconset"
iconutil -c icns "$work/Lyrics.iconset" -o "$app/Contents/Resources/Lyrics.icns"
codesign --force --sign - --timestamp=none "$app"
archive="Lyrics-Native-$version-universal.zip"
ditto -c -k --keepParent "$app" "$work/$archive"
ditto -x -k "$work/$archive" "$work/check"
extracted="$work/check/Lyrics Native.app"
codesign --verify --strict --all-architectures --verbose "$extracted"
xcrun lipo -archs "$extracted/Contents/MacOS/Lyrics"
xcrun lipo "$extracted/Contents/MacOS/Lyrics" -verify_arch arm64 x86_64
"$extracted/Contents/MacOS/Lyrics" --test
mv "$work/$archive" "dist/$archive"
cd dist
shasum -a 256 "$archive" | tee "$archive.sha256"
