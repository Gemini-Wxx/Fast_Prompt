#!/bin/zsh

set -euo pipefail
setopt null_glob

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PACKAGE_DIR="$ROOT_DIR/macos/FastPromptMac"
BUILD_DIR="$PACKAGE_DIR/.build/arm64-apple-macosx/release"
APP_DIR="$ROOT_DIR/dist/FastPromptMac.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
PLIST_TEMPLATE="$PACKAGE_DIR/Packaging/Info.plist"
EXECUTABLE_NAME="FastPromptMac"

echo "==> Building release binary"
swift build -c release --package-path "$PACKAGE_DIR"

if [[ ! -x "$BUILD_DIR/$EXECUTABLE_NAME" ]]; then
  echo "Release binary not found: $BUILD_DIR/$EXECUTABLE_NAME" >&2
  exit 1
fi

echo "==> Creating app bundle"
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BUILD_DIR/$EXECUTABLE_NAME" "$MACOS_DIR/$EXECUTABLE_NAME"
cp "$PLIST_TEMPLATE" "$CONTENTS_DIR/Info.plist"
chmod +x "$MACOS_DIR/$EXECUTABLE_NAME"

for resource_bundle in "$BUILD_DIR"/*.bundle "$BUILD_DIR"/*.resources; do
  if [[ -e "$resource_bundle" ]]; then
    echo "==> Copying runtime resource bundle: $(basename "$resource_bundle")"
    cp -R "$resource_bundle" "$RESOURCES_DIR/"
  fi
done

if [[ -f "$ROOT_DIR/dist/icon.png" ]]; then
  echo "==> Generating AppIcon.icns from icon.png"
  mkdir -p "$ROOT_DIR/dist/AppIcon.iconset"
  sips -s format png -z 16 16     "$ROOT_DIR/dist/icon.png" --out "$ROOT_DIR/dist/AppIcon.iconset/icon_16x16.png" >/dev/null 2>&1
  sips -s format png -z 32 32     "$ROOT_DIR/dist/icon.png" --out "$ROOT_DIR/dist/AppIcon.iconset/icon_16x16@2x.png" >/dev/null 2>&1
  sips -s format png -z 32 32     "$ROOT_DIR/dist/icon.png" --out "$ROOT_DIR/dist/AppIcon.iconset/icon_32x32.png" >/dev/null 2>&1
  sips -s format png -z 64 64     "$ROOT_DIR/dist/icon.png" --out "$ROOT_DIR/dist/AppIcon.iconset/icon_32x32@2x.png" >/dev/null 2>&1
  sips -s format png -z 128 128   "$ROOT_DIR/dist/icon.png" --out "$ROOT_DIR/dist/AppIcon.iconset/icon_128x128.png" >/dev/null 2>&1
  sips -s format png -z 256 256   "$ROOT_DIR/dist/icon.png" --out "$ROOT_DIR/dist/AppIcon.iconset/icon_128x128@2x.png" >/dev/null 2>&1
  sips -s format png -z 256 256   "$ROOT_DIR/dist/icon.png" --out "$ROOT_DIR/dist/AppIcon.iconset/icon_256x256.png" >/dev/null 2>&1
  sips -s format png -z 512 512   "$ROOT_DIR/dist/icon.png" --out "$ROOT_DIR/dist/AppIcon.iconset/icon_256x256@2x.png" >/dev/null 2>&1
  sips -s format png -z 512 512   "$ROOT_DIR/dist/icon.png" --out "$ROOT_DIR/dist/AppIcon.iconset/icon_512x512.png" >/dev/null 2>&1
  sips -s format png -z 1024 1024 "$ROOT_DIR/dist/icon.png" --out "$ROOT_DIR/dist/AppIcon.iconset/icon_512x512@2x.png" >/dev/null 2>&1
  iconutil -c icns "$ROOT_DIR/dist/AppIcon.iconset" -o "$RESOURCES_DIR/AppIcon.icns"
  rm -rf "$ROOT_DIR/dist/AppIcon.iconset"
fi
echo "==> Applying ad-hoc signature"
codesign --force --deep --sign - "$APP_DIR"

echo
echo "App bundle created:"
echo "  $APP_DIR"
echo
echo "Run with:"
echo "  open \"$APP_DIR\""
