#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Translate Turbo"
BIN_NAME="TranslaterTurbo"
BUNDLE_ID="com.translateturbo.app"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
INSTALL_MODE=0

for arg in "$@"; do
    case "$arg" in
        --install)
            INSTALL_MODE=1
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

echo "==> Building size-optimized release binary..."
SPM_ARGS=(-c release -Xswiftc -Osize)
if [[ "${SPM_DISABLE_SANDBOX:-0}" == "1" ]]; then
    SPM_ARGS+=(--disable-sandbox --manifest-cache none)
fi
if [[ -n "${SPM_CACHE_PATH:-}" ]]; then
    SPM_ARGS+=(--cache-path "$SPM_CACHE_PATH")
fi
if [[ -n "${SWIFT_MODULE_CACHE_PATH:-}" ]]; then
    SPM_ARGS+=(-Xswiftc -module-cache-path -Xswiftc "$SWIFT_MODULE_CACHE_PATH")
fi

cd "$ROOT_DIR"
swift build "${SPM_ARGS[@]}"

BIN_PATH="$(swift build "${SPM_ARGS[@]}" --show-bin-path)/$BIN_NAME"
if [[ ! -x "$BIN_PATH" ]]; then
    echo "Error: compiled binary not found at $BIN_PATH" >&2
    exit 1
fi

echo "==> Assembling $APP_BUNDLE..."
rm -rf "$BUILD_DIR/Translater Turbo.app" "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$BIN_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$BIN_NAME"
strip -x "$APP_BUNDLE/Contents/MacOS/$BIN_NAME"

BRAND_DIR="$ROOT_DIR/assets/brand"

if [[ -f "$ROOT_DIR/assets/logo.svg" ]]; then
    cp "$ROOT_DIR/assets/logo.svg" "$APP_BUNDLE/Contents/Resources/logo.svg"
fi

if [[ -f "$BRAND_DIR/lockup-dark-512.png" ]]; then
    cp "$BRAND_DIR/lockup-dark-512.png" "$APP_BUNDLE/Contents/Resources/BrandLockupDark.png"
fi
if [[ -f "$BRAND_DIR/lockup-light-512.png" ]]; then
    cp "$BRAND_DIR/lockup-light-512.png" "$APP_BUNDLE/Contents/Resources/BrandLockupLight.png"
fi
if [[ -f "$ROOT_DIR/assets/about-hero.jpg" ]]; then
    cp "$ROOT_DIR/assets/about-hero.jpg" "$APP_BUNDLE/Contents/Resources/AboutHero.jpg"
fi

echo "==> Generating app icon & menu bar template icon..."
SWIFT_ICON_ARGS=()
if [[ -n "${SWIFT_MODULE_CACHE_PATH:-}" ]]; then
    SWIFT_ICON_ARGS+=(-module-cache-path "$SWIFT_MODULE_CACHE_PATH")
fi
ICON_SOURCE="$BRAND_DIR/app-icon-1024.png"
swift "${SWIFT_ICON_ARGS[@]}" "$ROOT_DIR/scripts/generate-icon.swift" \
    --source "$ICON_SOURCE" \
    "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

MENUBAR_SOURCE="$BRAND_DIR/menubar-icon-512.png"
if [[ -f "$MENUBAR_SOURCE" ]]; then
    swift "${SWIFT_ICON_ARGS[@]}" "$ROOT_DIR/scripts/generate-icon.swift" \
        --source "$MENUBAR_SOURCE" \
        --template 36 \
        "$APP_BUNDLE/Contents/Resources/MenuBarIcon.png"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleExecutable</key>
    <string>$BIN_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>2.0.0</string>
    <key>CFBundleVersion</key>
    <string>20</string>
    <key>LSMinimumSystemVersion</key>
    <string>26.0</string>
    <key>LSUIElement</key>
    <false/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

echo "==> Signing app bundle..."
SIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
codesign --force --deep --sign "$SIGN_IDENTITY" --identifier "$BUNDLE_ID" "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "==> Built: $APP_BUNDLE"

if [[ "$INSTALL_MODE" -eq 1 ]]; then
    INSTALLED_APP="/Applications/$APP_NAME.app"
    INSTALLED_BIN="$INSTALLED_APP/Contents/MacOS/$BIN_NAME"
    AGENT_LABEL="com.translateturbo.agent"
    AGENT_PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"

    # Stop the running copy first. SIGTERM lets the app save notes, history and cache before it exits.
    WAS_RUNNING=0
    if pgrep -f "$INSTALLED_BIN" >/dev/null 2>&1; then
        WAS_RUNNING=1
        echo "==> Stopping the running Translate Turbo..."
        pkill -TERM -f "$INSTALLED_BIN" || true
        for _ in {1..50}; do
            pgrep -f "$INSTALLED_BIN" >/dev/null 2>&1 || break
            sleep 0.1
        done
        pkill -KILL -f "$INSTALLED_BIN" 2>/dev/null || true
    fi

    echo "==> Installing to $INSTALLED_APP..."
    rm -rf "$INSTALLED_APP"
    cp -R "$APP_BUNDLE" "$INSTALLED_APP"

    # An ad-hoc signature is tied to this exact build, so macOS forgets the Accessibility permission
    # after every reinstall. Local installs therefore get a stable identity (the signature then depends
    # on the certificate, not on the build). The bundle in build/ stays ad-hoc for DMG packaging.
    INSTALL_IDENTITY="$SIGN_IDENTITY"
    if [[ "$INSTALL_IDENTITY" == "-" ]]; then
        INSTALL_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
            | sed -n 's/.*"\(Apple Development: [^"]*\)".*/\1/p' | head -n 1)"
    fi

    if [[ -n "$INSTALL_IDENTITY" && "$INSTALL_IDENTITY" != "$SIGN_IDENTITY" ]]; then
        echo "==> Re-signing installed app with stable identity: $INSTALL_IDENTITY"
        codesign --force --deep --sign "$INSTALL_IDENTITY" --identifier "$BUNDLE_ID" "/Applications/$APP_NAME.app"
        codesign --verify --deep --strict "/Applications/$APP_NAME.app"
    elif [[ "$INSTALL_IDENTITY" == "-" || -z "$INSTALL_IDENTITY" ]]; then
        echo "Note: no stable signing identity found. macOS will ask for Accessibility again after every reinstall." >&2
        echo "      Set CODESIGN_IDENTITY to an 'Apple Development' certificate to avoid that." >&2
    fi

    echo "==> Installed to $INSTALLED_APP"

    # Start the new version the way the old one ran. The login agent is reloaded so launchd
    # picks up the new signature (a stale job refuses to start a re-signed binary).
    if [[ -f "$AGENT_PLIST" ]]; then
        echo "==> Restarting in the background via the login agent..."
        launchctl bootout "gui/$(id -u)/$AGENT_LABEL" >/dev/null 2>&1 || true
        sleep 0.4
        launchctl bootstrap "gui/$(id -u)" "$AGENT_PLIST" >/dev/null 2>&1 || true
        sleep 0.8
        if ! pgrep -f "$INSTALLED_BIN" >/dev/null 2>&1; then
            echo "==> Falling back to direct background launch..."
            open -g "$INSTALLED_APP" --args --background
        fi
    elif [[ "$WAS_RUNNING" -eq 1 ]]; then
        echo "==> Restarting in the background..."
        open -g "$INSTALLED_APP" --args --background
    fi
fi
