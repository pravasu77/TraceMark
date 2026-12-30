#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ "$(uname -s)" != Darwin ]]; then
    echo "This is a native macOS application. Compile it on a Mac." >&2
    exit 1
fi
if [[ $# -gt 1 || ( $# -eq 1 && "$1" != "--run" ) ]]; then
    echo "Usage: bash scripts/build.sh [--run]" >&2
    exit 1
fi
if pgrep -x TraceMark >/dev/null; then
    echo "Quit the existing TraceMark using its menu-bar Quit action, then retry." >&2
    exit 1
fi

SDK="$(xcrun --sdk macosx --show-sdk-path)"
ARCH="$(uname -m)"
mkdir -p "$ROOT/build"
# Build at a fresh path so macOS never has to modify the running/old app bundle.
BUILD_DIR="$(mktemp -d "$ROOT/build/tracemark.XXXXXXXX")"
APP="$BUILD_DIR/TraceMark.app"
CONTENTS="$APP/Contents"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"
cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"
plutil -lint "$CONTENTS/Info.plist"

xcrun --sdk macosx swiftc \
    -sdk "$SDK" -target "${ARCH}-apple-macosx14.0" -swift-version 5 \
    -parse-as-library -O \
    -framework AppKit -framework SwiftUI -framework Carbon -framework CoreGraphics \
    -framework ScreenCaptureKit -framework ImageIO -framework UniformTypeIdentifiers \
    "$ROOT"/Sources/*.swift \
    -o "$CONTENTS/MacOS/TraceMark"

codesign --force --sign - "$APP"
codesign --verify --strict --verbose=2 "$APP"
printf '\nBuilt: %s\nLaunch with: open "%s"\n' "$APP" "$APP"
if [[ "${1:-}" == "--run" ]]; then
    open "$APP"
fi
