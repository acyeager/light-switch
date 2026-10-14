#!/bin/zsh
set -euo pipefail

# Builds, signs and packages Light Switch for Mac App Store upload.
# Signing identities are found automatically in the keychain; override with
# APP_STORE_APP_IDENTITY / APP_STORE_INSTALLER_IDENTITY if you have several.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Light Switch"
TEAM_ID="3QA9FTU2LR"
APP_DIR="$ROOT_DIR/Build/$APP_NAME.app"
PKG_DIR="$ROOT_DIR/Build/AppStore"
PKG_PATH="$PKG_DIR/$APP_NAME.pkg"

find_identity() {
  security find-identity -v | grep -E "$1" | grep "($TEAM_ID)" | head -1 | sed -E 's/.*"(.*)"/\1/' || true
}

APP_IDENTITY="${APP_STORE_APP_IDENTITY:-$(find_identity 'Apple Distribution|3rd Party Mac Developer Application')}"
INSTALLER_IDENTITY="${APP_STORE_INSTALLER_IDENTITY:-$(find_identity 'Mac Installer Distribution|3rd Party Mac Developer Installer')}"

if [[ -z "$APP_IDENTITY" ]]; then
  echo "No Apple Distribution certificate for team $TEAM_ID in your keychain." >&2
  echo "Create one in Xcode > Settings > Accounts > Manage Certificates." >&2
  exit 1
fi
if [[ -z "$INSTALLER_IDENTITY" ]]; then
  echo "No Mac Installer Distribution certificate for team $TEAM_ID in your keychain." >&2
  echo "Create one in Xcode > Settings > Accounts > Manage Certificates." >&2
  exit 1
fi

echo "Signing app with:       $APP_IDENTITY"
echo "Signing installer with: $INSTALLER_IDENTITY"

APP_STORE_SIGNING=1 APP_STORE_APP_IDENTITY="$APP_IDENTITY" "$ROOT_DIR/Scripts/build.sh" >/dev/null

codesign --verify --deep --strict "$APP_DIR"

mkdir -p "$PKG_DIR"
productbuild \
  --component "$APP_DIR" /Applications \
  --sign "$INSTALLER_IDENTITY" \
  "$PKG_PATH"

echo "$PKG_PATH"
