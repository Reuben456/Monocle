#!/bin/bash
# Rebuilds the original WKWebView wrapper (the first Mac app, 1 Sep).
# The native app in the parent folder supersedes it; this is kept so the
# earlier version stays buildable.
set -euo pipefail
cd "$(dirname "$0")"

TARGET="$(uname -m)-apple-macos13.0"

APP="MonocleWeb.app"
rm -rf "$APP" build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build

swiftc -O -target "$TARGET" Sources/MakeIcon.swift -o build/makeicon
build/makeicon build/icon.png
ICONSET="build/Monocle.iconset"; mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z "$s" "$s" build/icon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  d=$((s * 2))
  sips -z "$d" "$d" build/icon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Monocle.icns"

swiftc -O -target "$TARGET" Sources/main.swift -o "$APP/Contents/MacOS/Monocle"
cp Resources/monocle.html "$APP/Contents/Resources/index.html"
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --deep --sign - "$APP"
echo "built $(pwd)/$APP"
