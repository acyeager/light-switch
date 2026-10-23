#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Light Switch"
BUILD_DIR="$ROOT_DIR/Build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
mkdir -p "$BUILD_DIR/ModuleCache"

swift \
  -module-cache-path "$BUILD_DIR/ModuleCache" \
  "$ROOT_DIR/Scripts/build_icns.swift" \
  "$ROOT_DIR"

swiftc \
  -parse-as-library \
  -module-cache-path "$BUILD_DIR/ModuleCache" \
  -target arm64-apple-macosx14.0 \
  -O \
  -framework Cocoa \
  -framework ServiceManagement \
  "$ROOT_DIR/Sources/LightSwitch/main.swift" \
  -o "$BUILD_DIR/$APP_NAME-arm64"

swiftc \
  -parse-as-library \
  -module-cache-path "$BUILD_DIR/ModuleCache" \
  -target x86_64-apple-macosx14.0 \
  -O \
  -framework Cocoa \
  -framework ServiceManagement \
  "$ROOT_DIR/Sources/LightSwitch/main.swift" \
  -o "$BUILD_DIR/$APP_NAME-x86_64"

lipo -create \
  "$BUILD_DIR/$APP_NAME-arm64" \
  "$BUILD_DIR/$APP_NAME-x86_64" \
  -output "$MACOS_DIR/$APP_NAME"

cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
# the toggle script the user installs into the app's Application Scripts folder on first launch
osacompile -o "$RESOURCES_DIR/ToggleAppearance.scpt" "$ROOT_DIR/Resources/ToggleAppearance.applescript"

# The App Store rejects any file carrying extended attributes such as com.apple.quarantine
# (a downloaded provisioning profile has it), so strip them all before signing.
strip_attrs() { xattr -cr "$APP_DIR"; }

if [[ "${APP_STORE_SIGNING:-0}" == "1" ]]; then
  CODESIGN_IDENTITY="${APP_STORE_APP_IDENTITY:--}"
  PROFILE="${APP_STORE_PROFILE:-$ROOT_DIR/Resources/embedded.provisionprofile}"
  if [[ ! -f "$PROFILE" ]]; then
    echo "Missing provisioning profile: $PROFILE" >&2
    exit 1
  fi
  cp "$PROFILE" "$CONTENTS_DIR/embedded.provisionprofile"
  strip_attrs
  codesign --force --sign "$CODESIGN_IDENTITY" --entitlements "$ROOT_DIR/Resources/LightSwitch.entitlements" "$APP_DIR" >/dev/null
else
  codesign --force --sign - "$APP_DIR" >/dev/null
fi

echo "$APP_DIR"
