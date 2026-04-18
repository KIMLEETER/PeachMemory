#!/bin/zsh

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="PeachMemory"
BUILD_DIR="$ROOT_DIR/.build/release"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
DMG_PATH="$DIST_DIR/$APP_NAME.dmg"
PLIST_PATH="$ROOT_DIR/Packaging/Info.plist"
TEMPLATE_PATH="$ROOT_DIR/Templates/peach-memory-template.csv"
ICON_SCRIPT_PATH="$ROOT_DIR/Scripts/generate_icon.py"
ICON_PATH="$ROOT_DIR/Assets/AppIcon.icns"

if [[ -f "$ICON_SCRIPT_PATH" ]]; then
  python3 "$ICON_SCRIPT_PATH"
fi

swift build -c release

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BUILD_DIR/$APP_NAME" "$MACOS_DIR/$APP_NAME"
cp "$PLIST_PATH" "$CONTENTS_DIR/Info.plist"

if [[ -f "$TEMPLATE_PATH" ]]; then
  cp "$TEMPLATE_PATH" "$RESOURCES_DIR/peach-memory-template.csv"
fi

if [[ -f "$ICON_PATH" ]]; then
  cp "$ICON_PATH" "$RESOURCES_DIR/AppIcon.icns"
fi

chmod +x "$MACOS_DIR/$APP_NAME"

if [[ -n "${APPLE_DEVELOPER_ID:-}" ]]; then
  codesign --force --deep --sign "$APPLE_DEVELOPER_ID" "$APP_DIR"
fi

rm -f "$DMG_PATH"
hdiutil create -volname "$APP_NAME" -srcfolder "$APP_DIR" -ov -format UDZO "$DMG_PATH"

echo "Created $APP_DIR"
echo "Created $DMG_PATH"
