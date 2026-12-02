#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="LazyPaste"
APP_VERSION="1.0.0"
BUNDLE_ID="io.lazypaste.app"
MIN_MACOS="13.0"

BUILD_DIR="${ROOT_DIR}/build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/lazypaste-module-cache}"
export SWIFTPM_CACHE_PATH="${SWIFTPM_CACHE_PATH:-/tmp/lazypaste-spm-cache}"
export TMPDIR="${TMPDIR:-/tmp}"

cd "${ROOT_DIR}"

echo "==> [1/5] Building Apple Silicon (arm64) release binary..."
swift build --disable-sandbox --scratch-path "${ROOT_DIR}/.build/arm64" -c release --arch arm64
ARM_BIN_DIR="$(swift build --disable-sandbox --scratch-path "${ROOT_DIR}/.build/arm64" -c release --arch arm64 --show-bin-path)"
ARM_BIN="${ARM_BIN_DIR}/${APP_NAME}"

echo "==> [2/5] Building Intel (x86_64) release binary..."
swift build --disable-sandbox --scratch-path "${ROOT_DIR}/.build/x86_64" -c release --arch x86_64
X86_BIN_DIR="$(swift build --disable-sandbox --scratch-path "${ROOT_DIR}/.build/x86_64" -c release --arch x86_64 --show-bin-path)"
X86_BIN="${X86_BIN_DIR}/${APP_NAME}"

if [[ ! -f "${ARM_BIN}" || ! -f "${X86_BIN}" ]]; then
    echo "Error: expected both arm64 (${ARM_BIN}) and x86_64 (${X86_BIN}) binaries to exist." >&2
    exit 1
fi

echo "==> [3/5] Assembling Universal Binary & App Bundle..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

lipo -create "${ARM_BIN}" "${X86_BIN}" -output "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

echo "==> [4/5] Generating AppIcon.icns..."
swift "${ROOT_DIR}/scripts/generate-icon.swift" "${RESOURCES_DIR}/AppIcon.icns"

cat > "${CONTENTS_DIR}/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>${MIN_MACOS}</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 LazyPaste Contributors. MIT License.</string>
</dict>
</plist>
EOF

echo "==> [5/5] Ad-hoc signing ${APP_NAME}.app..."
codesign --force --deep --sign - "${APP_BUNDLE}"

echo ""
echo "Build succeeded: ${APP_BUNDLE}"
lipo -info "${MACOS_DIR}/${APP_NAME}"
du -sh "${APP_BUNDLE}"

if [[ "${1:-}" == "--dmg" ]]; then
    DMG_PATH="${BUILD_DIR}/${APP_NAME}-${APP_VERSION}-universal.dmg"
    STAGE_DIR="${BUILD_DIR}/dmg-stage"
    rm -rf "${STAGE_DIR}" "${DMG_PATH}"
    mkdir -p "${STAGE_DIR}"
    cp -R "${APP_BUNDLE}" "${STAGE_DIR}/"
    ln -s /Applications "${STAGE_DIR}/Applications"
    hdiutil create -volname "${APP_NAME}" -srcfolder "${STAGE_DIR}" -ov -format UDZO "${DMG_PATH}"
    rm -rf "${STAGE_DIR}"
    echo "Created DMG: ${DMG_PATH}"
fi
