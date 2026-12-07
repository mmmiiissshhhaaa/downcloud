#!/usr/bin/env bash
# Build "build/DownCloud.app". Needs Xcode 26 or later.
set -euo pipefail
cd "$(dirname "$0")"

# Use Xcode's SDK even if the command line tools are selected or broken.
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}

app="build/DownCloud.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
xcrun --sdk macosx swiftc -O -parse-as-library \
  -target "$(uname -m)-apple-macos26.0" \
  app/App.swift app/Downloader.swift app/Mark.swift app/SwipeToClear.swift \
  -o "$app/Contents/MacOS/DownCloud"
xcrun --sdk macosx swiftc -parse-as-library app/Mark.swift app/MakeIcon.swift -o build/make-icon
build/make-icon build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cp app/Info.plist "$app/Contents/"
cp scdl.sh "$app/Contents/Resources/"
codesign --force --sign - "$app"
echo "built $PWD/$app"
