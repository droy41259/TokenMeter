#!/bin/bash
# Builds TokenMeter and packages it into a runnable .app bundle.
set -euo pipefail

APP_NAME="TokenMeter"
CONFIG="release"
cd "$(dirname "$0")"

echo "▶ Compiling ($CONFIG)…"
swift build -c "$CONFIG"

BIN_PATH="$(swift build -c "$CONFIG" --show-bin-path)/$APP_NAME"
APP_DIR="$APP_NAME.app"

echo "▶ Assembling $APP_DIR…"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/$APP_NAME"
cp Info.plist "$APP_DIR/Contents/Info.plist"

# Ad-hoc sign so macOS lets it run / use the Keychain locally.
codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || true

echo "✅ Built $APP_DIR"
echo "   Run it with:  open $APP_DIR"
