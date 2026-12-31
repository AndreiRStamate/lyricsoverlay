#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]]; then
    echo "Build this app on your Mac." >&2
    exit 1
fi
dest="$HOME/Applications/Lyrics Native.app"
previous=""
if [[ -e "$dest" || -L "$dest" ]]; then
    if [[ "${1:-}" != --update || -L "$dest" || ! -f "$dest/Contents/Info.plist" ]] ||
       [[ "$(plutil -extract CFBundleIdentifier raw -o - "$dest/Contents/Info.plist")" != local.lyrics.chromeoverlay.native ]]; then
        echo "Existing app left untouched. For Lyrics Native updates, quit Lyrics and run install.sh --update." >&2
        exit 1
    fi
    if pgrep -x Lyrics >/dev/null; then
        echo "Quit Lyrics from the music note menu before updating." >&2
        exit 1
    fi
    previous="$HOME/Applications/Lyrics Native-$(date +%Y%m%d-%H%M%S).app.backup"
fi
mkdir -p "$HOME/Applications"
work="$(mktemp -d "$HOME/Applications/.lyrics-build.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
bundle="$work/Lyrics.app"
bin="$bundle/Contents/MacOS/Lyrics"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp Info.plist "$bundle/Contents/Info.plist"
plutil -lint "$bundle/Contents/Info.plist"
export MACOSX_DEPLOYMENT_TARGET=13.0
echo "Compiling Lyrics for this Mac…"
xcrun swiftc -swift-version 5 -O Lyrics.swift -o "$bin"
"$bin" --test
# The app can still launch with Finder's default icon if icon generation fails.
if ! (xcrun swift Icon.swift "$work/Lyrics.iconset" && iconutil -c icns "$work/Lyrics.iconset" -o "$bundle/Contents/Resources/Lyrics.icns"); then
    echo "Custom icon unavailable. Using the default icon." >&2
fi
codesign --force --sign - --timestamp=none "$bundle"
codesign --verify --strict "$bundle"
if [[ -n "$previous" ]]; then
    [[ ! -e "$previous" && ! -L "$previous" ]] || exit 1
    mv "$dest" "$previous"
    echo "Previous app saved in $previous"
fi
if ! mv "$bundle" "$dest"; then
    if [[ -n "$previous" && ! -e "$dest" ]]; then mv "$previous" "$dest"; fi
    exit 1
fi
echo "Installed $dest. Look for the music note in the menu bar."
open "$dest"
