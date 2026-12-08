#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Translate Turbo"
APP_BUNDLE="$ROOT_DIR/build/$APP_NAME.app"
RELEASE_DIR="$ROOT_DIR/releases"
DMG_NAME="Translate-Turbo-macOS.dmg"
DMG_PATH="$RELEASE_DIR/$DMG_NAME"
BG_IMAGE="$ROOT_DIR/assets/dmg-background.png"

if [[ ! -d "$APP_BUNDLE" ]]; then
    "$ROOT_DIR/scripts/build-app.sh"
fi

mkdir -p "$RELEASE_DIR"
rm -f "$RELEASE_DIR/Translate-Turbo-v1.0.0-macOS.dmg" "$DMG_PATH"

STAGE_DIR="$(mktemp -d /tmp/translate-turbo-dmg.XXXXXX)"
RW_DMG="$(mktemp /tmp/translate-turbo-rw.XXXXXX).dmg"
rm -f "$RW_DMG"
MOUNT_POINT="/Volumes/$APP_NAME"
ATTACHED=0

cleanup() {
    if [[ "$ATTACHED" -eq 1 && -d "$MOUNT_POINT" ]]; then
        hdiutil detach "$MOUNT_POINT" -force >/dev/null 2>&1 || true
    fi
    rm -rf "$STAGE_DIR" "$RW_DMG"
}
trap cleanup EXIT

cp -R "$APP_BUNDLE" "$STAGE_DIR/$APP_NAME.app"
ln -s /Applications "$STAGE_DIR/Applications"

STYLED_OK=0
if [[ -f "$BG_IMAGE" ]]; then
    mkdir -p "$STAGE_DIR/.background"
    cp "$BG_IMAGE" "$STAGE_DIR/.background/dmg-background.png"

    echo "==> Building styled DMG image..."
    if hdiutil create \
        -volname "$APP_NAME" \
        -srcfolder "$STAGE_DIR" \
        -ov \
        -format UDRW \
        -size 32m \
        "$RW_DMG" >/dev/null; then

        # Detach any stale volume with the same name first
        if [[ -d "$MOUNT_POINT" ]]; then
            hdiutil detach "$MOUNT_POINT" -force >/dev/null 2>&1 || true
        fi

        if hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG" >/dev/null; then
            ATTACHED=1
            sleep 1
            if osascript >/dev/null 2>&1 <<EOF
tell application "Finder"
    tell disk "$APP_NAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {240, 200, 900, 620}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 112
        set text size of viewOptions to 13
        set background picture of viewOptions to file ".background:dmg-background.png"
        set position of item "$APP_NAME.app" of container window to {175, 205}
        set position of item "Applications" of container window to {485, 205}
        close
        open
        update without registering applications
        delay 2
    end tell
end tell
EOF
            then
                STYLED_OK=1
            else
                echo "Note: Finder layout AppleScript skipped; converting clean DMG." >&2
            fi
            sync
            hdiutil detach "$MOUNT_POINT" >/dev/null || hdiutil detach "$MOUNT_POINT" -force >/dev/null
            ATTACHED=0
            if [[ "$STYLED_OK" -eq 1 ]]; then
                echo "==> Compressing styled DMG..."
                hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH"
            fi
        fi
    fi
fi

if [[ "$STYLED_OK" -eq 0 && ! -f "$DMG_PATH" ]]; then
    echo "==> Creating DMG installer at $DMG_PATH..."
    rm -rf "$STAGE_DIR/.background"
    hdiutil create \
        -volname "$APP_NAME" \
        -srcfolder "$STAGE_DIR" \
        -ov \
        -format UDZO \
        "$DMG_PATH"
fi

echo "==> Verifying DMG..."
hdiutil verify "$DMG_PATH"
ls -lh "$DMG_PATH"
