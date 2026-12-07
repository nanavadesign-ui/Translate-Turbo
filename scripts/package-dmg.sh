#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Translate Turbo"
APP_BUNDLE="$ROOT_DIR/build/$APP_NAME.app"
RELEASE_DIR="$ROOT_DIR/releases"
DMG_NAME="Translate-Turbo-macOS.dmg"
DMG_PATH="$RELEASE_DIR/$DMG_NAME"

if [[ ! -d "$APP_BUNDLE" ]]; then
    "$ROOT_DIR/scripts/build-app.sh"
fi

mkdir -p "$RELEASE_DIR"
rm -f "$RELEASE_DIR/Translate-Turbo-v1.0.0-macOS.dmg" "$DMG_PATH"

STAGE_DIR="$(mktemp -d /tmp/translate-turbo-dmg.XXXXXX)"
trap 'rm -rf "$STAGE_DIR"' EXIT

cp -R "$APP_BUNDLE" "$STAGE_DIR/$APP_NAME.app"
ln -s /Applications "$STAGE_DIR/Applications"

echo "==> Creating DMG installer at $DMG_PATH..."
hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$STAGE_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH"

echo "==> Verifying DMG..."
hdiutil verify "$DMG_PATH"
ls -lh "$DMG_PATH"
