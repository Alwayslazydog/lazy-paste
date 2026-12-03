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

CREATE_DMG=false
CREATE_ZIP=false
SIGN_IDENTITY="-"
NOTARIZE_PROFILE=""
ENTITLEMENTS_FILE="${ROOT_DIR}/Packaging/LazyPaste-Direct.entitlements"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dmg)
            CREATE_DMG=true
            shift
            ;;
        --zip)
            CREATE_ZIP=true
            shift
            ;;
        --release)
            CREATE_DMG=true
            CREATE_ZIP=true
            shift
            ;;
        --sign)
            SIGN_IDENTITY="$2"
            shift 2
            ;;
        --notarize-profile)
            NOTARIZE_PROFILE="$2"
            CREATE_DMG=true
            CREATE_ZIP=true
            shift 2
            ;;
        --appstore)
            ENTITLEMENTS_FILE="${ROOT_DIR}/Packaging/LazyPaste-AppStore.entitlements"
            shift
            ;;
        *)
            echo "Unknown option: $1" >&2
            echo "Usage: $0 [--dmg] [--zip] [--release] [--sign \"Developer ID Application: ...\"] [--notarize-profile <profile>] [--appstore]" >&2
            exit 1
            ;;
    esac
done

# Auto-detect Developer ID Application identity if notarization is requested and --sign was omitted
if [[ -n "${NOTARIZE_PROFILE}" && "${SIGN_IDENTITY}" == "-" ]]; then
    DETECTED_ID="$(security find-identity -v -p codesigning | awk -F'"' '/Developer ID Application:/ {print $2; exit}')"
    if [[ -z "${DETECTED_ID}" ]]; then
        echo "Error: --notarize-profile requires a 'Developer ID Application' certificate in your Keychain." >&2
        exit 1
    fi
    SIGN_IDENTITY="${DETECTED_ID}"
fi

export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/lazypaste-module-cache}"
export SWIFTPM_CACHE_PATH="${SWIFTPM_CACHE_PATH:-/tmp/lazypaste-spm-cache}"
export TMPDIR="${TMPDIR:-/tmp}"

cd "${ROOT_DIR}"

echo "==> [1/6] Building Apple Silicon (arm64) release binary..."
swift build --disable-sandbox --scratch-path "${ROOT_DIR}/.build/arm64" -c release --arch arm64
ARM_BIN_DIR="$(swift build --disable-sandbox --scratch-path "${ROOT_DIR}/.build/arm64" -c release --arch arm64 --show-bin-path)"
ARM_BIN="${ARM_BIN_DIR}/${APP_NAME}"

echo "==> [2/6] Building Intel (x86_64) release binary..."
swift build --disable-sandbox --scratch-path "${ROOT_DIR}/.build/x86_64" -c release --arch x86_64
X86_BIN_DIR="$(swift build --disable-sandbox --scratch-path "${ROOT_DIR}/.build/x86_64" -c release --arch x86_64 --show-bin-path)"
X86_BIN="${X86_BIN_DIR}/${APP_NAME}"

if [[ ! -f "${ARM_BIN}" || ! -f "${X86_BIN}" ]]; then
    echo "Error: expected both arm64 (${ARM_BIN}) and x86_64 (${X86_BIN}) binaries to exist." >&2
    exit 1
fi

echo "==> [3/6] Assembling Universal Binary & App Bundle..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

lipo -create "${ARM_BIN}" "${X86_BIN}" -output "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

echo "==> [4/6] Generating AppIcon.icns..."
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
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.productivity</string>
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

echo "==> [5/6] Signing ${APP_NAME}.app (Identity: ${SIGN_IDENTITY})..."
if [[ "${SIGN_IDENTITY}" == "-" ]]; then
    codesign --force --deep --sign - "${APP_BUNDLE}"
else
    codesign --force --deep --options runtime --timestamp \
        --entitlements "${ENTITLEMENTS_FILE}" \
        --sign "${SIGN_IDENTITY}" \
        "${APP_BUNDLE}"
fi
codesign --verify --deep --strict "${APP_BUNDLE}"

echo ""
echo "Build succeeded: ${APP_BUNDLE}"
lipo -info "${MACOS_DIR}/${APP_NAME}"
du -sh "${APP_BUNDLE}"

DMG_PATH="${BUILD_DIR}/${APP_NAME}-${APP_VERSION}-universal.dmg"
ZIP_PATH="${BUILD_DIR}/${APP_NAME}-${APP_VERSION}-universal.zip"

if [[ "${CREATE_ZIP}" == "true" ]]; then
    rm -f "${ZIP_PATH}"
    ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${ZIP_PATH}"
    echo "Created ZIP: ${ZIP_PATH}"
fi

if [[ "${CREATE_DMG}" == "true" ]]; then
    STAGE_DIR="${BUILD_DIR}/dmg-stage"
    rm -rf "${STAGE_DIR}" "${DMG_PATH}"
    mkdir -p "${STAGE_DIR}"
    cp -R "${APP_BUNDLE}" "${STAGE_DIR}/"
    ln -s /Applications "${STAGE_DIR}/Applications"
    hdiutil create -volname "${APP_NAME}" -srcfolder "${STAGE_DIR}" -ov -format UDZO "${DMG_PATH}"
    rm -rf "${STAGE_DIR}"
    if [[ "${SIGN_IDENTITY}" != "-" ]]; then
        codesign --force --timestamp --sign "${SIGN_IDENTITY}" "${DMG_PATH}"
    fi
    echo "Created DMG: ${DMG_PATH}"
fi

if [[ -n "${NOTARIZE_PROFILE}" ]]; then
    echo "==> [6/6] Submitting to Apple Notary Service (profile: ${NOTARIZE_PROFILE})..."
    xcrun notarytool submit "${DMG_PATH}" --keychain-profile "${NOTARIZE_PROFILE}" --wait
    xcrun stapler staple "${DMG_PATH}"
    xcrun stapler validate "${DMG_PATH}"

    if [[ "${CREATE_ZIP}" == "true" ]]; then
        xcrun notarytool submit "${ZIP_PATH}" --keychain-profile "${NOTARIZE_PROFILE}" --wait
        xcrun stapler staple "${APP_BUNDLE}"
        rm -f "${ZIP_PATH}"
        ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${ZIP_PATH}"
    fi

    spctl --assess --type execute --verbose=4 "${APP_BUNDLE}"
    echo "Notarization & stapling succeeded!"
else
    echo "==> [6/6] Skipping notarization (pass --notarize-profile <profile> once Developer ID certificate is ready)."
fi
