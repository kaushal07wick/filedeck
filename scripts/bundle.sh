#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
bin=$(swift build -c release --show-bin-path)
app=dist/FileDeck.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$bin/FileDeck" "$app/Contents/MacOS/FileDeck"
cp scripts/Info.plist "$app/Contents/Info.plist"
ditto "$bin/FileDeck_FileDeck.bundle" "$app/Contents/Resources/FileDeck_FileDeck.bundle"
cp FreeUI-LICENSE.txt "$app/Contents/Resources/"
swift scripts/icon.swift
iconutil -c icns .build/FileDeck.iconset -o "$app/Contents/Resources/FileDeck.icns"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
printf '%s\n' "$PWD/$app"
