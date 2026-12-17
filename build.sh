#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

# The SDK would otherwise stamp a minos newer than the running OS,
# and LaunchServices refuses the bundle with -10825.
TARGET="$(uname -m)-apple-macos14.0"

APP="Monocle.app"
rm -rf "$APP" build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build

echo "> icon"
swiftc -O -target "$TARGET" Tools/MakeIcon.swift -o build/makeicon
build/makeicon build/icon.png
ICONSET="build/Monocle.iconset"
mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z "$s" "$s" build/icon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  d=$((s * 2))
  sips -z "$d" "$d" build/icon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Monocle.icns"

echo "> compile"
swiftc -parse-as-library -O -swift-version 5 -target "$TARGET" \
  Sources/Theme.swift \
  Sources/Store.swift \
  Sources/Haze.swift \
  Sources/LensView.swift \
  Sources/QueueView.swift \
  Sources/RootView.swift \
  Sources/MonocleApp.swift \
  -o "$APP/Contents/MacOS/Monocle"

cp Resources/Info.plist "$APP/Contents/Info.plist"

echo "> sign"
codesign --force --deep --sign - "$APP"

echo "built $(pwd)/$APP"
