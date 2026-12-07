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

BRAND_DIR="$ROOT_DIR/translator-turbo-brand/translator-turbo-brand"

if [[ -f "$BRAND_DIR/svg/03-brandmark-icon/turbo-03-brandmark-icon_color-dark-bg.svg" ]]; then
    cp "$BRAND_DIR/svg/03-brandmark-icon/turbo-03-brandmark-icon_color-dark-bg.svg" "$APP_BUNDLE/Contents/Resources/logo.svg"
elif [[ -f "$ROOT_DIR/assets/logo.svg" ]]; then
    cp "$ROOT_DIR/assets/logo.svg" "$APP_BUNDLE/Contents/Resources/logo.svg"
fi

if [[ -f "$BRAND_DIR/png/turbo-06-horizontal-oneline_color-dark-bg_512px.png" ]]; then
    cp "$BRAND_DIR/png/turbo-06-horizontal-oneline_color-dark-bg_512px.png" "$APP_BUNDLE/Contents/Resources/BrandLockupDark.png"
fi
if [[ -f "$BRAND_DIR/png/turbo-06-horizontal-oneline_color-light-bg_512px.png" ]]; then
    cp "$BRAND_DIR/png/turbo-06-horizontal-oneline_color-light-bg_512px.png" "$APP_BUNDLE/Contents/Resources/BrandLockupLight.png"
fi

echo "==> Generating app icon & menu bar template icon..."
SWIFT_ICON_ARGS=()
if [[ -n "${SWIFT_MODULE_CACHE_PATH:-}" ]]; then
    SWIFT_ICON_ARGS+=(-module-cache-path "$SWIFT_MODULE_CACHE_PATH")
fi
ICON_SOURCE="$BRAND_DIR/app-icon/ios-macos/turbo-icon-1024-opaque.png"
if [[ ! -f "$ICON_SOURCE" ]]; then
    ICON_SOURCE="$ROOT_DIR/assets/logo-source.webp"
fi
swift "${SWIFT_ICON_ARGS[@]}" "$ROOT_DIR/scripts/generate-icon.swift" \
    --source "$ICON_SOURCE" \
    "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

MENUBAR_SOURCE="$BRAND_DIR/png/turbo-05-micro-favicon_mono-black_512px.png"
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
    <string>1.7.0</string>
    <key>CFBundleVersion</key>
    <string>9</string>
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
    echo "==> Installing to /Applications/$APP_NAME.app..."
    rm -rf "/Applications/$APP_NAME.app"
    cp -R "$APP_BUNDLE" "/Applications/$APP_NAME.app"
    echo "==> Installed to /Applications/$APP_NAME.app"
fi
