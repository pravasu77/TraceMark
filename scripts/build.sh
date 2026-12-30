#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/TraceMark.app"
CONTENTS="$APP/Contents"

if [[ "$(uname -s)" != Darwin ]]; then
    echo "This is a native macOS application. Compile it on a Mac." >&2
    exit 1
fi

SDK="$(xcrun --sdk macosx --show-sdk-path)"
ARCH="$(uname -m)"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"
cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"
plutil -lint "$CONTENTS/Info.plist"

xcrun --sdk macosx swiftc \
    -sdk "$SDK" -target "${ARCH}-apple-macosx14.0" -swift-version 5 \
    -parse-as-library -O \
    -framework AppKit -framework Carbon -framework CoreGraphics \
    -framework ScreenCaptureKit -framework ImageIO -framework UniformTypeIdentifiers \
    "$ROOT/Sources/TraceMark.swift" \
    -o "$CONTENTS/MacOS/TraceMark"

# Generate a local ad-hoc signature; no paid developer certificate needed.
codesign --force --sign - "$APP"
codesign --verify --strict --verbose=2 "$APP"
printf '\nBuilt: %s\nLaunch with: open "%s"\n' "$APP" "$APP"
