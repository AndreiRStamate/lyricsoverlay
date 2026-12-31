#!/bin/bash
# Compare fresh processes without installing or modifying the user's app.
set -euo pipefail
cd "$(dirname "$0")"
[[ "$(uname -s)" == Darwin ]] || { echo "Run on macOS with Xcode tools." >&2; exit 1; }
mode="${1:---setup}"
case "$mode" in
    --live) echo "Keep one YouTube song playing in Chrome. Allow Automation for both test apps. No lyric requests will be made." ;;
    --setup) echo "Setup only: compile the scripts or construct native requests with mock responses. No playback required." ;;
    *) echo "Usage: bash benchmark.sh [--setup|--live]" >&2; exit 2 ;;
esac
export MACOSX_DEPLOYMENT_TARGET=13.0
root="${TMPDIR:-/tmp}"
if [[ "$mode" == --live ]]; then
    root="$HOME/Applications"
    mkdir -p "$root"
fi
scratch="$(mktemp -d "$root/lyrics-benchmark.XXXXXXXX")"
trap 'rm -rf "$scratch"' EXIT
for variant in AppleScript Native; do
    bundle="$scratch/$variant.app"
    mkdir -p "$bundle/Contents/MacOS"
    cp Info.plist "$bundle/Contents/"
    plutil -replace CFBundleIdentifier -string "local.lyrics.benchmark.$variant" "$bundle/Contents/Info.plist"
    plutil -replace CFBundleName -string "Lyrics $variant Benchmark" "$bundle/Contents/Info.plist"
    plutil -replace CFBundleDisplayName -string "Lyrics $variant Benchmark" "$bundle/Contents/Info.plist"
    exe="$bundle/Contents/MacOS/Lyrics"
    flags=(-swift-version 5 -O -D MEASURE_BRIDGE)
    if [[ "$variant" == AppleScript ]]; then flags+=(-D APPLESCRIPT_BASELINE); fi
    xcrun swiftc "${flags[@]}" Lyrics.swift -o "$exe"
    codesign --force --sign - --timestamp=none "$bundle"
    "$exe" --test
done
echo "Host $(uname -m), macOS $(sw_vers -productVersion), $mode"
order=(AppleScript Native)
if [[ "$mode" == --setup ]]; then order+=(Native AppleScript AppleScript Native); fi
status=0
for variant in "${order[@]}"; do
    echo "$variant"
    if "$scratch/$variant.app/Contents/MacOS/Lyrics" "$mode"; then
        :
    else
        status=$?
        echo "$variant failed (exit $status). Its measurements are incomplete." >&2
        if [[ "$status" -eq 130 || "$status" -eq 143 ]]; then exit "$status"; fi
    fi
done
exit "$status"
